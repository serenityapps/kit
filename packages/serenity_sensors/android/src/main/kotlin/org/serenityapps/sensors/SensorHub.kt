package org.serenityapps.sensors

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Display
import io.flutter.plugin.common.EventChannel

/**
 * The phone's motion sensors and display rotation, shared by the two event streams. Everything runs on the main
 * looper: sensor events, the display listener, the stall watchdog and the Flutter sinks.
 */
internal class SensorHub(context: Context) {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val displays = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    val main = Handler(Looper.getMainLooper())

    /** Display.getRotation of the default display, kept current by [displayListener] while a stream runs. */
    var rotation: Int = currentRotation()
        private set

    var rate: SensorRate = SensorRate.UI
        private set

    private var displayUsers = 0
    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) = Unit
        override fun onDisplayRemoved(displayId: Int) = Unit
        override fun onDisplayChanged(displayId: Int) {
            if (displayId == Display.DEFAULT_DISPLAY) rotation = currentRotation()
        }
    }

    val gravity = GravityStream(this)
    val heading = HeadingStream(this)

    fun sensor(type: Int): Sensor? = sensors.getDefaultSensor(type)

    /** What `availability()` answers in Dart. */
    fun availability(): Map<String, Boolean> {
        val accelerometer = sensor(Sensor.TYPE_ACCELEROMETER) != null
        val magnetometer = sensor(Sensor.TYPE_MAGNETIC_FIELD) != null
        return mapOf(
            "gravity" to (sensor(Sensor.TYPE_GRAVITY) != null || accelerometer),
            "heading" to (magnetometer && (sensor(Sensor.TYPE_ROTATION_VECTOR) != null || accelerometer)),
        )
    }

    fun setRate(rate: SensorRate) {
        if (rate == this.rate) return
        this.rate = rate
        gravity.restart()
        heading.restart()
    }

    fun register(listener: SensorEventListener, sensor: Sensor): Boolean =
        sensors.registerListener(listener, sensor, rate.periodMicros, main)

    fun unregister(listener: SensorEventListener) = sensors.unregisterListener(listener)

    fun acquireDisplay() {
        if (displayUsers++ == 0) {
            rotation = currentRotation()
            displays.registerDisplayListener(displayListener, main)
        }
    }

    fun releaseDisplay() {
        if (displayUsers > 0 && --displayUsers == 0) displays.unregisterDisplayListener(displayListener)
    }

    fun dispose() {
        gravity.onCancel(null)
        heading.onCancel(null)
    }

    private fun currentRotation(): Int = displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation ?: Rotation.ROTATION_0
}

/**
 * One EventChannel stream: sensors registered while Dart listens, a typed error when a sensor is missing
 * (`missing`) or goes quiet for [SensorRate.stallMillis] (`stopped`, once per stall), never a silent end.
 */
internal abstract class SensorStream(protected val hub: SensorHub, private val name: String) :
    EventChannel.StreamHandler, SensorEventListener {
    private var sink: EventChannel.EventSink? = null
    private var lastEventAt = 0L
    private var stallReported = false

    private val watchdog = object : Runnable {
        override fun run() {
            val events = sink ?: return
            val quiet = SystemClock.elapsedRealtime() - lastEventAt
            if (quiet >= hub.rate.stallMillis && !stallReported) {
                stallReported = true
                events.error("stopped", "no $name sensor event for $quiet ms", null)
            }
            hub.main.postDelayed(this, hub.rate.stallMillis / 2)
        }
    }

    private var running = false

    /** Registers the sensors for the current rate; false when the phone lacks one. */
    protected abstract fun start(): Boolean

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        sink = events
        if (!start()) {
            hub.unregister(this)
            events.error("missing", "this phone has no $name sensor", null)
            return
        }
        running = true
        hub.acquireDisplay()
        lastEventAt = SystemClock.elapsedRealtime()
        stallReported = false
        hub.main.postDelayed(watchdog, hub.rate.stallMillis / 2)
    }

    override fun onCancel(arguments: Any?) {
        stop()
        sink = null
    }

    /** Re-registers at the hub's new rate while running. */
    fun restart() {
        if (!running) return
        hub.unregister(this)
        if (!start()) sink?.error("stopped", "the $name sensor did not restart at the new rate", null)
    }

    private fun stop() {
        hub.main.removeCallbacks(watchdog)
        hub.unregister(this)
        if (running) hub.releaseDisplay()
        running = false
    }

    protected fun emit(event: Map<String, Any>) {
        lastEventAt = SystemClock.elapsedRealtime()
        stallReported = false
        sink?.success(event)
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
}

/** `rawGravity` (and `tilt`, derived in Dart): TYPE_GRAVITY, else a low-passed accelerometer. */
internal class GravityStream(hub: SensorHub) : SensorStream(hub, "gravity") {
    private var lowPass: GravityLowPass? = null

    override fun start(): Boolean {
        val gravity = hub.sensor(Sensor.TYPE_GRAVITY)
        if (gravity != null) {
            lowPass = null
            return hub.register(this, gravity)
        }
        val accelerometer = hub.sensor(Sensor.TYPE_ACCELEROMETER) ?: return false
        lowPass = GravityLowPass()
        return hub.register(this, accelerometer)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val raw = doubleArrayOf(event.values[0].toDouble(), event.values[1].toDouble(), event.values[2].toDouble())
        val natural = lowPass?.add(raw, event.timestamp) ?: raw
        emit(GravitySample(SensorMath.toScreen(natural, hub.rotation), event.timestamp / 1_000L).toMap())
    }
}

/**
 * `heading`: TYPE_ROTATION_VECTOR with the magnetometer for the field strength and calibration; without a
 * rotation vector, SensorManager.getRotationMatrix's method on a low-passed accelerometer and the (calibrated)
 * magnetometer. Accuracy is the lowest that the rotation vector and the magnetometer report.
 */
internal class HeadingStream(hub: SensorHub) : SensorStream(hub, "heading") {
    private var fused = false
    private val accuracy = AccuracyTracker()
    private val gravityLowPass = GravityLowPass()
    private var gravity: DoubleArray? = null
    private var field = Double.NaN

    override fun start(): Boolean {
        accuracy.reset()
        gravityLowPass.reset()
        gravity = null
        field = Double.NaN
        val magnetometer = hub.sensor(Sensor.TYPE_MAGNETIC_FIELD) ?: return false
        val rotationVector = hub.sensor(Sensor.TYPE_ROTATION_VECTOR)
        val other = rotationVector ?: hub.sensor(Sensor.TYPE_ACCELEROMETER) ?: return false
        fused = rotationVector != null
        return hub.register(this, other) && hub.register(this, magnetometer)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val v = event.values
        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> {
                accuracy.update(Sensor.TYPE_MAGNETIC_FIELD, event.accuracy)
                val m = doubleArrayOf(v[0].toDouble(), v[1].toDouble(), v[2].toDouble())
                field = SensorMath.magnitude(m)
                if (!fused) {
                    val g = gravity ?: return
                    val r = SensorMath.rotationMatrix(g, m) ?: return
                    emit(SensorMath.heading(r, hub.rotation, accuracy.level, field, event.timestamp / 1_000L).toMap())
                }
            }
            Sensor.TYPE_ACCELEROMETER -> {
                val a = doubleArrayOf(v[0].toDouble(), v[1].toDouble(), v[2].toDouble())
                gravity = gravityLowPass.add(a, event.timestamp)
            }
            Sensor.TYPE_ROTATION_VECTOR -> {
                accuracy.update(Sensor.TYPE_ROTATION_VECTOR, event.accuracy)
                if (field.isNaN()) return
                val r = SensorMath.rotationMatrixFromVector(DoubleArray(minOf(v.size, 4)) { v[it].toDouble() })
                emit(SensorMath.heading(r, hub.rotation, accuracy.level, field, event.timestamp / 1_000L).toMap())
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD || sensor.type == Sensor.TYPE_ROTATION_VECTOR) {
            this.accuracy.update(sensor.type, accuracy)
        }
    }
}

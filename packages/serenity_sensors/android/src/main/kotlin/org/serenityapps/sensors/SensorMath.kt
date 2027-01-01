package org.serenityapps.sensors

import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.sqrt

// Pure Kotlin, no android.* imports, so the JVM unit tests cover all of it (PLT-17b). Frames:
// - natural: the device's own sensor frame (Android SensorEvent: x right, y top, z out of the screen, in the
//   device's natural orientation);
// - screen: the same axes relative to the screen's current top, which is what Dart gets (serenity_sensors
//   Vector3);
// - world: east, north, up (Android's rotation matrices map natural → world).
// Rotation matrices are row-major DoubleArray(9): world = R · natural.

/** Surface.ROTATION_0..ROTATION_270, as quarter turns (Display.getRotation). */
internal object Rotation {
    const val ROTATION_0 = 0
    const val ROTATION_90 = 1
    const val ROTATION_180 = 2
    const val ROTATION_270 = 3
}

internal object SensorMath {
    private const val DEGREES_PER_RADIAN = 180.0 / PI

    /** Below this, `getRotationMatrix`'s east vector is too short to trust (free fall, near a magnetic pole). */
    private const val MIN_EAST_NORM = 0.1

    /**
     * [v] in the natural frame, as seen from the screen's current top when the display is turned [rotation]
     * quarter turns (Display.getRotation). ROTATION_90: the device's right edge (+x) is the screen's top.
     */
    fun toScreen(v: DoubleArray, rotation: Int): DoubleArray = when (rotation and 3) {
        Rotation.ROTATION_90 -> doubleArrayOf(-v[1], v[0], v[2])
        Rotation.ROTATION_180 -> doubleArrayOf(-v[0], -v[1], v[2])
        Rotation.ROTATION_270 -> doubleArrayOf(v[1], -v[0], v[2])
        else -> doubleArrayOf(v[0], v[1], v[2])
    }

    /** The inverse of [toScreen]: a screen-frame vector in the natural frame. */
    fun toNatural(v: DoubleArray, rotation: Int): DoubleArray = toScreen(v, (4 - (rotation and 3)) and 3)

    /**
     * Rotation matrix of a TYPE_ROTATION_VECTOR sample (x·sin(θ/2), y·sin(θ/2), z·sin(θ/2)[, cos(θ/2)]), the
     * same as SensorManager.getRotationMatrixFromVector.
     */
    fun rotationMatrixFromVector(v: DoubleArray): DoubleArray {
        val q1 = v[0]
        val q2 = v[1]
        val q3 = v[2]
        val q0 = if (v.size >= 4) {
            v[3]
        } else {
            val w = 1 - q1 * q1 - q2 * q2 - q3 * q3
            if (w > 0) sqrt(w) else 0.0
        }
        val sqQ1 = 2 * q1 * q1
        val sqQ2 = 2 * q2 * q2
        val sqQ3 = 2 * q3 * q3
        val q1q2 = 2 * q1 * q2
        val q3q0 = 2 * q3 * q0
        val q1q3 = 2 * q1 * q3
        val q2q0 = 2 * q2 * q0
        val q2q3 = 2 * q2 * q3
        val q1q0 = 2 * q1 * q0
        return doubleArrayOf(
            1 - sqQ2 - sqQ3, q1q2 - q3q0, q1q3 + q2q0,
            q1q2 + q3q0, 1 - sqQ1 - sqQ3, q2q3 - q1q0,
            q1q3 - q2q0, q2q3 + q1q0, 1 - sqQ1 - sqQ2,
        )
    }

    /**
     * Rotation matrix from [gravity] (pointing away from the ground, as an accelerometer at rest reports it) and
     * the [magnetic] field, both in the natural frame: the same as SensorManager.getRotationMatrix. Null when the
     * two are nearly parallel or one is zero (free fall, near a magnetic pole); the caller skips that sample.
     */
    fun rotationMatrix(gravity: DoubleArray, magnetic: DoubleArray): DoubleArray? {
        val (ax, ay, az) = gravity
        val (ex, ey, ez) = magnetic
        var hx = ey * az - ez * ay
        var hy = ez * ax - ex * az
        var hz = ex * ay - ey * ax
        val normH = sqrt(hx * hx + hy * hy + hz * hz)
        val normA = sqrt(ax * ax + ay * ay + az * az)
        if (normH < MIN_EAST_NORM || normA == 0.0) return null
        hx /= normH
        hy /= normH
        hz /= normH
        val nx = ax / normA
        val ny = ay / normA
        val nz = az / normA
        val mx = ny * hz - nz * hy
        val my = nz * hx - nx * hz
        val mz = nx * hy - ny * hx
        return doubleArrayOf(hx, hy, hz, mx, my, mz, nx, ny, nz)
    }

    /** [v] (natural frame) in world coordinates (east, north, up). */
    fun toWorld(r: DoubleArray, v: DoubleArray): DoubleArray = doubleArrayOf(
        r[0] * v[0] + r[1] * v[1] + r[2] * v[2],
        r[3] * v[0] + r[4] * v[1] + r[5] * v[2],
        r[6] * v[0] + r[7] * v[1] + r[8] * v[2],
    )

    /** [degrees] wrapped into [0, 360). */
    fun wrap360(degrees: Double): Double {
        val w = degrees % 360.0
        val r = if (w < 0) w + 360.0 else w
        return if (r >= 360.0 || r == 0.0) 0.0 else r
    }

    /** Compass bearing of a world vector's horizontal part, degrees clockwise from north. */
    private fun bearing(world: DoubleArray): Double = wrap360(atan2(world[0], world[1]) * DEGREES_PER_RADIAN)

    /** Pitch and roll (degrees) of a screen-frame gravity vector, as serenity_sensors' TiltReading.fromGravity. */
    fun pitchRoll(g: DoubleArray): Pair<Double, Double> {
        val (x, y, z) = g
        return Pair(
            atan2(y, sqrt(x * x + z * z)) * DEGREES_PER_RADIAN,
            atan2(x, sqrt(y * y + z * z)) * DEGREES_PER_RADIAN,
        )
    }

    /**
     * Both headings, pitch and roll of the device whose orientation is [r], with the display turned [rotation]
     * quarter turns. The screen's top axis and the back camera (natural -z) are projected on the horizontal
     * plane; each is meaningless when that axis is close to vertical, and Dart picks the one that isn't
     * (PointingAxisSelector).
     */
    fun heading(
        r: DoubleArray,
        rotation: Int,
        accuracy: Int,
        fieldMicroTesla: Double,
        timestampMicros: Long,
    ): HeadingSample {
        val top = toNatural(doubleArrayOf(0.0, 1.0, 0.0), rotation)
        val back = doubleArrayOf(0.0, 0.0, -1.0)
        // The world's up in the natural frame is R's third row: gravity as an accelerometer at rest reports it.
        val up = toScreen(doubleArrayOf(r[6], r[7], r[8]), rotation)
        val (pitch, roll) = pitchRoll(up)
        return HeadingSample(
            screenTop = bearing(toWorld(r, top)),
            backCamera = bearing(toWorld(r, back)),
            pitch = pitch,
            roll = roll,
            accuracy = accuracy,
            fieldMicroTesla = fieldMicroTesla,
            timestampMicros = timestampMicros,
        )
    }

    /** Magnitude of a vector. */
    fun magnitude(v: DoubleArray): Double = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])

    /** Android's SENSOR_STATUS_* value (NO_CONTACT -1 … ACCURACY_HIGH 3) as 0 (unreliable) … 3 (high). */
    fun accuracyLevel(status: Int): Int = status.coerceIn(0, 3)
}

/** One gravity sample in the screen frame, m/s², with the sensor event time in microseconds. */
internal data class GravitySample(val x: Double, val y: Double, val z: Double, val timestampMicros: Long) {
    constructor(v: DoubleArray, timestampMicros: Long) : this(v[0], v[1], v[2], timestampMicros)

    /** The event sent on `serenityapps/sensors/gravity` (decoded by serenity_sensors' NativeOrientationSource). */
    fun toMap(): Map<String, Any> = mapOf("x" to x, "y" to y, "z" to z, "t" to timestampMicros)
}

/** One heading sample; [accuracy] is 0 (unreliable) … 3 (high). */
internal data class HeadingSample(
    val screenTop: Double,
    val backCamera: Double,
    val pitch: Double,
    val roll: Double,
    val accuracy: Int,
    val fieldMicroTesla: Double,
    val timestampMicros: Long,
) {
    /** The event sent on `serenityapps/sensors/heading`. */
    fun toMap(): Map<String, Any> = mapOf(
        "screenTop" to screenTop,
        "backCamera" to backCamera,
        "pitch" to pitch,
        "roll" to roll,
        "accuracy" to accuracy,
        "field" to fieldMicroTesla,
        "t" to timestampMicros,
    )
}

/**
 * Gravity from a raw accelerometer when the phone has no TYPE_GRAVITY sensor: a low-pass weighted by the
 * events' own timestamps (1 - e^(-dt/τ)), like serenity_sensors' TiltFilter, so it is the same at any rate.
 */
internal class GravityLowPass(private val timeConstantNanos: Long = 150_000_000L) {
    private var value: DoubleArray? = null
    private var lastNanos = 0L

    fun add(sample: DoubleArray, timestampNanos: Long): DoubleArray {
        val previous = value
        if (previous == null) {
            lastNanos = timestampNanos
            return sample.copyOf().also { value = it }
        }
        if (timestampNanos <= lastNanos) return previous
        val w = 1 - exp(-(timestampNanos - lastNanos).toDouble() / timeConstantNanos)
        lastNanos = timestampNanos
        return DoubleArray(3) { previous[it] + w * (sample[it] - previous[it]) }.also { value = it }
    }

    fun reset() {
        value = null
    }
}

/**
 * Heading accuracy from the sensors it depends on: the lowest level any of them reports (Android calibration
 * status), unreliable before any report.
 */
internal class AccuracyTracker {
    private val levels = HashMap<Int, Int>()

    fun update(sensorType: Int, status: Int) {
        levels[sensorType] = SensorMath.accuracyLevel(status)
    }

    val level: Int get() = levels.values.minOrNull() ?: 0

    fun reset() = levels.clear()
}

/** SensorRate in Dart: `ui` about 60 Hz, `economy` 5 Hz. */
internal enum class SensorRate(val periodMicros: Int) {
    UI(16_667),
    ECONOMY(200_000),
    ;

    /** How long without an event before a running sensor is reported as stopped. */
    val stallMillis: Long get() = maxOf(2_000L, periodMicros / 100L)

    companion object {
        fun parse(name: String?): SensorRate? = when (name) {
            "ui" -> UI
            "economy" -> ECONOMY
            else -> null
        }
    }
}

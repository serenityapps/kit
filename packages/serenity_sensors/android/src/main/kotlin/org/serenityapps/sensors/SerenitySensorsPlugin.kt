package org.serenityapps.sensors

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * serenity_sensors on Android (PLT-17b, kit ADR 0005): `serenityapps/sensors` answers `availability` and
 * `setRate`; `serenityapps/sensors/gravity` and `serenityapps/sensors/heading` stream samples while Dart listens.
 * Events are maps decoded by NativeOrientationSource in Dart (see GravitySample.toMap and HeadingSample.toMap).
 */
class SerenitySensorsPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var hub: SensorHub? = null
    private var methods: MethodChannel? = null
    private var gravity: EventChannel? = null
    private var heading: EventChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val hub = SensorHub(binding.applicationContext)
        this.hub = hub
        methods = MethodChannel(binding.binaryMessenger, "serenityapps/sensors").also {
            it.setMethodCallHandler(this)
        }
        gravity = EventChannel(binding.binaryMessenger, "serenityapps/sensors/gravity").also {
            it.setStreamHandler(hub.gravity)
        }
        heading = EventChannel(binding.binaryMessenger, "serenityapps/sensors/heading").also {
            it.setStreamHandler(hub.heading)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods?.setMethodCallHandler(null)
        gravity?.setStreamHandler(null)
        heading?.setStreamHandler(null)
        hub?.dispose()
        methods = null
        gravity = null
        heading = null
        hub = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val hub = hub ?: return result.error("detached", "serenity_sensors is not attached", null)
        when (call.method) {
            "availability" -> result.success(hub.availability())
            "setRate" -> {
                val rate = SensorRate.parse(call.argument<String>("rate"))
                    ?: return result.error("bad-args", "rate must be ui or economy", null)
                hub.setRate(rate)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}

# 0005. Sensors are native code in kit, not a plugin

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
`sensors_plus` gives raw, uncalibrated magnetometer data on iOS; heading needs the platforms' own sensor fusion. `flutter_compass` is unmaintained.

## Decision
`serenity_sensors` wraps no plugin: Android uses the rotation-vector, gravity and accelerometer/magnetometer sensors; iOS uses `CMDeviceMotion` with `.xMagneticNorthZVertical`. Both remap to the display rotation.

## Consequences
More native code to own and test (JVM unit tests, simulator tests, maintainer device checks), but accurate headings and no unneeded dependency.

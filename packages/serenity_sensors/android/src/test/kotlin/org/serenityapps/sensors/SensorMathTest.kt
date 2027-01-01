package org.serenityapps.sensors

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

private const val EPS = 1e-9
private const val ANGLE_EPS = 1e-6
private const val G = 9.80665

private fun rad(degrees: Double) = Math.toRadians(degrees)

/** The shortest distance between two angles, degrees. */
private fun arc(a: Double, b: Double): Double {
    val d = abs(a - b) % 360.0
    return if (d > 180) 360 - d else d
}

private fun assertAngle(message: String, expected: Double, actual: Double, eps: Double = ANGLE_EPS) {
    if (arc(expected, actual) > eps) throw AssertionError("$message: expected $expected°, got $actual°")
}

private fun assertMatrix(expected: DoubleArray, actual: DoubleArray, eps: Double = 1e-9) =
    assertArrayEquals(expected, actual, eps)

/**
 * The rotation matrix (natural → world) of a phone whose screen's top axis points at compass bearing [yaw],
 * raised [pitch] above the horizon, with its right edge raised [roll] (roll 0 in these tests unless given),
 * while the display is turned [rotation] quarter turns. Built from the screen frame's axes in world
 * coordinates, so it checks SensorMath against geometry, not against itself.
 */
private fun pose(yaw: Double, pitch: Double, rotation: Int, roll: Double = 0.0): DoubleArray {
    val y = rad(yaw)
    val p = rad(pitch)
    val r = rad(roll)
    // Screen axes before roll: right (horizontal), top (yaw, pitch), out of the screen = right × top.
    val right0 = doubleArrayOf(cos(y), -sin(y), 0.0)
    val top = doubleArrayOf(sin(y) * cos(p), cos(y) * cos(p), sin(p))
    val out0 = cross(right0, top)
    // Roll about the top axis: the right edge goes up by `roll`.
    val right = DoubleArray(3) { right0[it] * cos(r) + out0[it] * sin(r) }
    val out = cross(right, top)
    // Column j of R is the world direction of natural axis j.
    val columns = (0..2).map { j ->
        val e = DoubleArray(3).also { it[j] = 1.0 }
        val s = SensorMath.toScreen(e, rotation)
        DoubleArray(3) { right[it] * s[0] + top[it] * s[1] + out[it] * s[2] }
    }
    return DoubleArray(9) { columns[it % 3][it / 3] }
}

private fun cross(a: DoubleArray, b: DoubleArray) = doubleArrayOf(
    a[1] * b[2] - a[2] * b[1],
    a[2] * b[0] - a[0] * b[2],
    a[0] * b[1] - a[1] * b[0],
)

/** The natural-frame vector whose world coordinates are [w] (Rᵀ · w). */
private fun toNaturalFrame(r: DoubleArray, w: DoubleArray) = doubleArrayOf(
    r[0] * w[0] + r[3] * w[1] + r[6] * w[2],
    r[1] * w[0] + r[4] * w[1] + r[7] * w[2],
    r[2] * w[0] + r[5] * w[1] + r[8] * w[2],
)

/** The unit quaternion of a rotation matrix, as a 4-value TYPE_ROTATION_VECTOR sample (x, y, z, w). */
private fun rotationVector(r: DoubleArray): DoubleArray {
    val trace = r[0] + r[4] + r[8]
    return if (trace > 0) {
        val s = sqrt(trace + 1) * 2
        doubleArrayOf((r[7] - r[5]) / s, (r[2] - r[6]) / s, (r[3] - r[1]) / s, s / 4)
    } else if (r[0] > r[4] && r[0] > r[8]) {
        val s = sqrt(1 + r[0] - r[4] - r[8]) * 2
        doubleArrayOf(s / 4, (r[1] + r[3]) / s, (r[2] + r[6]) / s, (r[7] - r[5]) / s)
    } else if (r[4] > r[8]) {
        val s = sqrt(1 + r[4] - r[0] - r[8]) * 2
        doubleArrayOf((r[1] + r[3]) / s, s / 4, (r[5] + r[7]) / s, (r[2] - r[6]) / s)
    } else {
        val s = sqrt(1 + r[8] - r[0] - r[4]) * 2
        doubleArrayOf((r[2] + r[6]) / s, (r[5] + r[7]) / s, s / 4, (r[3] - r[1]) / s)
    }
}

private val ROTATIONS = listOf(Rotation.ROTATION_0, Rotation.ROTATION_90, Rotation.ROTATION_180, Rotation.ROTATION_270)
private val IDENTITY = doubleArrayOf(1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0)

class DisplayRemapTest {
    @Test
    fun portraitKeepsTheNaturalFrame() {
        assertArrayEquals(doubleArrayOf(1.0, 2.0, 3.0), SensorMath.toScreen(doubleArrayOf(1.0, 2.0, 3.0), 0), EPS)
    }

    @Test
    fun uprightInEachRotationReadsGravityAlongTheScreensTop() {
        // Held upright with the screen's top up, gravity (pointing away from the ground) is along that top in
        // the natural frame: +y in portrait, +x when the right edge is the top (ROTATION_90), -y upside down,
        // -x on the other side (ROTATION_270). Each must read (0, g, 0) on the screen.
        val natural = mapOf(
            Rotation.ROTATION_0 to doubleArrayOf(0.0, G, 0.0),
            Rotation.ROTATION_90 to doubleArrayOf(G, 0.0, 0.0),
            Rotation.ROTATION_180 to doubleArrayOf(0.0, -G, 0.0),
            Rotation.ROTATION_270 to doubleArrayOf(-G, 0.0, 0.0),
        )
        for ((rotation, g) in natural) {
            assertArrayEquals("rotation $rotation", doubleArrayOf(0.0, G, 0.0), SensorMath.toScreen(g, rotation), EPS)
        }
    }

    @Test
    fun rightEdgeDownReadsNegativeXInEveryRotation() {
        val natural = mapOf(
            Rotation.ROTATION_0 to doubleArrayOf(-G, 0.0, 0.0),
            Rotation.ROTATION_90 to doubleArrayOf(0.0, G, 0.0),
            Rotation.ROTATION_180 to doubleArrayOf(G, 0.0, 0.0),
            Rotation.ROTATION_270 to doubleArrayOf(0.0, -G, 0.0),
        )
        for ((rotation, g) in natural) {
            assertArrayEquals("rotation $rotation", doubleArrayOf(-G, 0.0, 0.0), SensorMath.toScreen(g, rotation), EPS)
        }
    }

    @Test
    fun zNeverChanges() {
        for (rotation in ROTATIONS) {
            assertEquals(5.0, SensorMath.toScreen(doubleArrayOf(1.0, 2.0, 5.0), rotation)[2], EPS)
        }
    }

    @Test
    fun toNaturalUndoesToScreen() {
        val v = doubleArrayOf(0.3, -1.7, 9.1)
        for (rotation in ROTATIONS) {
            assertArrayEquals(v, SensorMath.toNatural(SensorMath.toScreen(v, rotation), rotation), EPS)
            assertArrayEquals(v, SensorMath.toScreen(SensorMath.toNatural(v, rotation), rotation), EPS)
        }
    }

    @Test
    fun onlyTheLowTwoBitsOfTheRotationCount() {
        val v = doubleArrayOf(1.0, 2.0, 3.0)
        assertArrayEquals(SensorMath.toScreen(v, 1), SensorMath.toScreen(v, 5), EPS)
    }
}

class RotationMatrixTest {
    @Test
    fun zeroRotationVectorIsIdentity() {
        assertMatrix(IDENTITY, SensorMath.rotationMatrixFromVector(doubleArrayOf(0.0, 0.0, 0.0)))
        assertMatrix(IDENTITY, SensorMath.rotationMatrixFromVector(doubleArrayOf(0.0, 0.0, 0.0, 1.0)))
    }

    @Test
    fun threeValueVectorDerivesW() {
        // 90° about z (turned left, top now points west): q = (0, 0, sin 45°, cos 45°).
        val s = sin(rad(45.0))
        assertMatrix(
            SensorMath.rotationMatrixFromVector(doubleArrayOf(0.0, 0.0, s, cos(rad(45.0)))),
            SensorMath.rotationMatrixFromVector(doubleArrayOf(0.0, 0.0, s)),
        )
    }

    @Test
    fun outOfRangeThreeValueVectorClampsW() {
        // Rounding can push x² + y² + z² over 1; w is then 0, not NaN.
        val r = SensorMath.rotationMatrixFromVector(doubleArrayOf(0.0, 0.0, 1.0000001))
        r.forEach { assert(!it.isNaN()) }
    }

    @Test
    fun rotationVectorMatchesThePose() {
        for (rotation in ROTATIONS) {
            for (yaw in listOf(0.0, 37.0, 135.0, 250.0, 359.0)) {
                for (pitch in listOf(-60.0, 0.0, 35.0, 80.0)) {
                    val r = pose(yaw, pitch, rotation, roll = 12.0)
                    assertMatrix(r, SensorMath.rotationMatrixFromVector(rotationVector(r)), 1e-9)
                }
            }
        }
    }

    @Test
    fun flatFacingNorthFromGravityAndFieldIsIdentity() {
        // Face up, top to magnetic north; the field points north and down (northern hemisphere).
        val r = SensorMath.rotationMatrix(doubleArrayOf(0.0, 0.0, G), doubleArrayOf(0.0, 22.0, -42.0))
        assertNotNull(r)
        assertMatrix(IDENTITY, r!!)
    }

    @Test
    fun gravityAndFieldMatchThePose() {
        val fieldWorld = doubleArrayOf(0.0, 19.0, -45.0)
        for (rotation in ROTATIONS) {
            for (yaw in listOf(10.0, 95.0, 181.0, 300.0)) {
                for (pitch in listOf(-35.0, 0.0, 35.0, 70.0)) {
                    val r = pose(yaw, pitch, rotation, roll = -8.0)
                    val gravity = toNaturalFrame(r, doubleArrayOf(0.0, 0.0, G))
                    val field = toNaturalFrame(r, fieldWorld)
                    assertMatrix(r, SensorMath.rotationMatrix(gravity, field)!!, 1e-9)
                }
            }
        }
    }

    @Test
    fun parallelGravityAndFieldGiveNoMatrix() {
        assertNull(SensorMath.rotationMatrix(doubleArrayOf(0.0, 0.0, G), doubleArrayOf(0.0, 0.0, -50.0)))
    }

    @Test
    fun zeroGravityGivesNoMatrix() {
        assertNull(SensorMath.rotationMatrix(doubleArrayOf(0.0, 0.0, 0.0), doubleArrayOf(0.0, 20.0, -40.0)))
    }
}

class HeadingTest {
    private fun heading(r: DoubleArray, rotation: Int) = SensorMath.heading(r, rotation, 3, 48.0, 1_000L)

    @Test
    fun flatFacingNorth() {
        val h = heading(IDENTITY, Rotation.ROTATION_0)
        assertAngle("screen top", 0.0, h.screenTop)
        assertAngle("pitch", 0.0, h.pitch)
        assertAngle("roll", 0.0, h.roll)
    }

    @Test
    fun flatFacingEast() {
        val h = heading(pose(90.0, 0.0, Rotation.ROTATION_0), Rotation.ROTATION_0)
        assertAngle("screen top", 90.0, h.screenTop)
    }

    @Test
    fun tilted35DegreesReadsTheSameHeadingOnBothAxesInEveryRotation() {
        // The done-when's 35° pitch case: the screen's top axis and the back camera point the same way on the
        // horizontal plane, so both headings equal the yaw; pitch reads 35 and roll 0 in every display rotation.
        for (rotation in ROTATIONS) {
            for (yaw in listOf(0.0, 45.0, 90.0, 200.0, 315.0, 359.5)) {
                val h = heading(pose(yaw, 35.0, rotation), rotation)
                assertAngle("screen top, rotation $rotation, yaw $yaw", yaw, h.screenTop)
                assertAngle("back camera, rotation $rotation, yaw $yaw", yaw, h.backCamera)
                assertAngle("pitch, rotation $rotation, yaw $yaw", 35.0, h.pitch)
                assertAngle("roll, rotation $rotation, yaw $yaw", 0.0, h.roll)
            }
        }
    }

    @Test
    fun tilted35DegreesFromTheRotationVector() {
        // The same case through the TYPE_ROTATION_VECTOR path the plugin takes.
        for (rotation in ROTATIONS) {
            val r = SensorMath.rotationMatrixFromVector(rotationVector(pose(120.0, 35.0, rotation)))
            val h = heading(r, rotation)
            assertAngle("screen top, rotation $rotation", 120.0, h.screenTop)
            assertAngle("back camera, rotation $rotation", 120.0, h.backCamera)
            assertAngle("pitch, rotation $rotation", 35.0, h.pitch)
        }
    }

    @Test
    fun tilted35DegreesFromGravityAndField() {
        // The same case through the accelerometer + magnetometer fallback.
        for (rotation in ROTATIONS) {
            val r0 = pose(250.0, 35.0, rotation)
            val r = SensorMath.rotationMatrix(
                toNaturalFrame(r0, doubleArrayOf(0.0, 0.0, G)),
                toNaturalFrame(r0, doubleArrayOf(0.0, 20.0, -43.0)),
            )!!
            val h = heading(r, rotation)
            assertAngle("screen top, rotation $rotation", 250.0, h.screenTop)
            assertAngle("back camera, rotation $rotation", 250.0, h.backCamera)
            assertAngle("pitch, rotation $rotation", 35.0, h.pitch)
        }
    }

    @Test
    fun tiltedDownwardsTheBackCameraPointsTheOtherWay() {
        // Top lowered 35°: the back camera looks up and behind the top axis, so the two headings differ by 180°.
        for (rotation in ROTATIONS) {
            val h = heading(pose(30.0, -35.0, rotation), rotation)
            assertAngle("screen top", 30.0, h.screenTop)
            assertAngle("back camera", 210.0, h.backCamera)
            assertAngle("pitch", -35.0, h.pitch)
        }
    }

    @Test
    fun uprightUsesTheBackCamera() {
        for (rotation in ROTATIONS) {
            val h = heading(pose(75.0, 90.0, rotation), rotation)
            assertAngle("back camera, rotation $rotation", 75.0, h.backCamera)
            assertAngle("pitch, rotation $rotation", 90.0, h.pitch)
        }
    }

    @Test
    fun landscapeHeadingFollowsTheScreensTopNotTheNaturalTop() {
        // Flat, the device's natural top pointing west; turned to ROTATION_90 the screen's top is the natural
        // right edge, which points north.
        val r = pose(0.0, 0.0, Rotation.ROTATION_90)
        val naturalTop = SensorMath.toWorld(r, doubleArrayOf(0.0, 1.0, 0.0))
        assertArrayEquals(doubleArrayOf(-1.0, 0.0, 0.0), naturalTop, 1e-12)
        assertAngle("screen top", 0.0, heading(r, Rotation.ROTATION_90).screenTop)
        assertAngle("read as portrait", 270.0, heading(r, Rotation.ROTATION_0).screenTop)
    }

    @Test
    fun rollIsTheRightEdgeAboveTheHorizon() {
        for (rotation in ROTATIONS) {
            val h = heading(pose(0.0, 0.0, rotation, roll = 20.0), rotation)
            assertAngle("roll, rotation $rotation", 20.0, h.roll)
            assertAngle("pitch, rotation $rotation", 0.0, h.pitch)
        }
    }

    @Test
    fun headingsStayIn0To360() {
        val h = heading(pose(359.99, 35.0, 0), 0)
        assert(h.screenTop >= 0 && h.screenTop < 360) { "screenTop ${h.screenTop}" }
        assert(h.backCamera >= 0 && h.backCamera < 360) { "backCamera ${h.backCamera}" }
    }

    @Test
    fun carriesAccuracyFieldAndTimestamp() {
        val h = SensorMath.heading(IDENTITY, 0, 2, 51.5, 123_456L)
        assertEquals(2, h.accuracy)
        assertEquals(51.5, h.fieldMicroTesla, EPS)
        assertEquals(123_456L, h.timestampMicros)
    }
}

class SamplesTest {
    @Test
    fun wrap360() {
        assertEquals(0.0, SensorMath.wrap360(360.0), EPS)
        assertEquals(0.0, SensorMath.wrap360(-0.0), EPS)
        assertEquals(350.0, SensorMath.wrap360(-10.0), EPS)
        assertEquals(10.0, SensorMath.wrap360(730.0), EPS)
        assertEquals(0.0, SensorMath.wrap360(-1e-18), EPS)
    }

    @Test
    fun pitchRollOfGravity() {
        val (pitch, roll) = SensorMath.pitchRoll(doubleArrayOf(0.0, G, 0.0))
        assertEquals(90.0, pitch, EPS)
        assertEquals(0.0, roll, EPS)
    }

    @Test
    fun magnitude() {
        assertEquals(5.0, SensorMath.magnitude(doubleArrayOf(3.0, 0.0, 4.0)), EPS)
    }

    @Test
    fun gravityEventMap() {
        assertEquals(
            mapOf("x" to 1.0, "y" to 2.0, "z" to 3.0, "t" to 42L),
            GravitySample(doubleArrayOf(1.0, 2.0, 3.0), 42L).toMap(),
        )
    }

    @Test
    fun headingEventMap() {
        assertEquals(
            mapOf(
                "screenTop" to 10.0, "backCamera" to 190.0, "pitch" to -35.0, "roll" to 1.0, "accuracy" to 1,
                "field" to 47.0, "t" to 7L,
            ),
            HeadingSample(10.0, 190.0, -35.0, 1.0, 1, 47.0, 7L).toMap(),
        )
    }

    @Test
    fun accuracyLevels() {
        assertEquals(0, SensorMath.accuracyLevel(-1)) // SENSOR_STATUS_NO_CONTACT
        assertEquals(0, SensorMath.accuracyLevel(0))
        assertEquals(1, SensorMath.accuracyLevel(1))
        assertEquals(2, SensorMath.accuracyLevel(2))
        assertEquals(3, SensorMath.accuracyLevel(3))
        assertEquals(3, SensorMath.accuracyLevel(9))
    }

    @Test
    fun accuracyTrackerTakesTheLowest() {
        val t = AccuracyTracker()
        assertEquals(0, t.level)
        t.update(11, 3)
        assertEquals(3, t.level)
        t.update(2, 1)
        assertEquals(1, t.level)
        t.update(2, 3)
        assertEquals(3, t.level)
        t.reset()
        assertEquals(0, t.level)
    }

    @Test
    fun rates() {
        assertEquals(SensorRate.UI, SensorRate.parse("ui"))
        assertEquals(SensorRate.ECONOMY, SensorRate.parse("economy"))
        assertNull(SensorRate.parse("fast"))
        assertNull(SensorRate.parse(null))
        assertEquals(2_000L, SensorRate.UI.stallMillis)
        assertEquals(2_000L, SensorRate.ECONOMY.stallMillis)
    }
}

class GravityLowPassTest {
    @Test
    fun firstSamplePassesThrough() {
        val f = GravityLowPass()
        val s = doubleArrayOf(1.0, 2.0, 3.0)
        val out = f.add(s, 0L)
        assertArrayEquals(s, out, EPS)
        s[0] = 99.0
        assertEquals("keeps its own copy", 1.0, f.add(doubleArrayOf(1.0, 2.0, 3.0), 0L)[0], EPS)
    }

    @Test
    fun weightsByTime() {
        val f = GravityLowPass(timeConstantNanos = 100_000_000L)
        f.add(doubleArrayOf(0.0, 0.0, 0.0), 0L)
        // After one time constant, 1 - 1/e of the step.
        val out = f.add(doubleArrayOf(10.0, 0.0, 0.0), 100_000_000L)
        assertEquals(10 * (1 - Math.exp(-1.0)), out[0], 1e-12)
    }

    @Test
    fun sameAtAnyRate() {
        val fast = GravityLowPass(100_000_000L)
        val slow = GravityLowPass(100_000_000L)
        fast.add(doubleArrayOf(0.0, 0.0, 0.0), 0L)
        slow.add(doubleArrayOf(0.0, 0.0, 0.0), 0L)
        var last = doubleArrayOf()
        for (i in 1..10) last = fast.add(doubleArrayOf(10.0, 0.0, 0.0), i * 20_000_000L)
        val once = slow.add(doubleArrayOf(10.0, 0.0, 0.0), 200_000_000L)
        assertEquals(once[0], last[0], 1e-9)
    }

    @Test
    fun ignoresOldSamplesAndResets() {
        val f = GravityLowPass()
        f.add(doubleArrayOf(1.0, 1.0, 1.0), 10L)
        assertArrayEquals(doubleArrayOf(1.0, 1.0, 1.0), f.add(doubleArrayOf(5.0, 5.0, 5.0), 10L), EPS)
        f.reset()
        assertArrayEquals(doubleArrayOf(5.0, 5.0, 5.0), f.add(doubleArrayOf(5.0, 5.0, 5.0), 5L), EPS)
    }
}

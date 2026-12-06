package com.coffeehauslabs.nightingale_tv

import java.io.File
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Runs the shared test vectors (audio-tracks D3) against [AudioChoice], as
 *  test/audio_tracks_test.dart runs them against the Dart rule. */
class AudioChoiceTest {
    private fun fixture(): File {
        var dir: File? = File("").absoluteFile
        while (dir != null) {
            val f = File(dir, "test/fixtures/audio_choice_cases.json")
            if (f.isFile) return f
            dir = dir.parentFile
        }
        error("audio_choice_cases.json not found")
    }

    private fun str(o: JSONObject, key: String): String? = if (o.has(key) && !o.isNull(key)) o.getString(key) else null

    @Test
    fun sharedVectors() {
        val cases = JSONObject(fixture().readText()).getJSONArray("cases")
        assertTrue(cases.length() >= 20)
        val failures = mutableListOf<String>()
        for (i in 0 until cases.length()) {
            val c = cases.getJSONObject(i)
            val list: JSONArray = c.getJSONArray("tracks")
            val tracks = (0 until list.length()).map { n ->
                val t = list.getJSONObject(n)
                AudioChoice.Track(
                    position = n,
                    language = str(t, "language"),
                    title = str(t, "title"),
                    isDefault = t.optBoolean("default"),
                    commentaryFlag = t.optBoolean("commentary"),
                    descriptionFlag = t.optBoolean("description"),
                )
            }
            val pick = c.optJSONObject("picked")?.let { AudioChoice.Pick(it.getInt("position"), str(it, "language")) }
            val rule = AudioChoice.Rule(str(c, "preferred"), c.optBoolean("description"), pick)
            val expect: Int? = if (c.isNull("expect")) null else c.getInt("expect")
            val got = AudioChoice.choose(tracks, rule)?.position
            if (got != expect) failures.add("${c.getString("name")}: expected $expect, got $got")
        }
        assertEquals(emptyList<String>(), failures)
    }

    @Test
    fun languageCodes() {
        assertEquals("de", AudioChoice.normalizeLanguage("ger"))
        assertEquals("de", AudioChoice.normalizeLanguage("deu"))
        assertEquals("en", AudioChoice.normalizeLanguage("en-US"))
        assertEquals(null, AudioChoice.normalizeLanguage("und"))
    }
}

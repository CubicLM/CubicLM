part of 'cubicapp_templates.dart';

const _quizMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.widget.*
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    private val questions = listOf(
        Triple("What is 2 + 2?", listOf("3", "4", "5", "6"), 1),
        Triple("Capital of Japan?", listOf("Seoul", "Tokyo", "Beijing", "Bangkok"), 1),
        Triple("Which planet is closest to the Sun?", listOf("Venus", "Earth", "Mercury", "Mars"), 2),
        Triple("1 km = ?", listOf("100m", "1000m", "10000m", "10m"), 1),
        Triple("Square root of 9?", listOf("2", "4", "3", "5"), 2)
    )
    private var current = 0
    private var score = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showQuestion()
    }

    private fun showQuestion() {
        if (current >= questions.size) {
            val tv = TextView(this).apply {
                text = "Score: $score / ${questions.size}"
                textSize = 22f
                setPadding(32, 32, 32, 32)
            }
            setContentView(tv)
            return
        }
        val (q, options, _) = questions[current]
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
        }
        layout.addView(TextView(this).apply {
            text = q; textSize = 20f; setPadding(0, 0, 0, 24)
        })
        for ((_, opt) in options.withIndex()) {
            val btn = Button(this).apply {
                text = opt
                setOnClickListener { checkAnswer(options.indexOf(opt)) }
            }
            layout.addView(btn)
        }
        setContentView(layout)
    }

    private fun checkAnswer(selected: Int) {
        if (selected == questions[current].third) score++
        current++
        showQuestion()
    }
}
''';

// ─── Export all templates ───────────────────────────────────────────────


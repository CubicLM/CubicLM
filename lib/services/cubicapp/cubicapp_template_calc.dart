part of 'cubicapp_templates.dart';

const _calcLayoutXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp">

    <TextView
        android:id="@+id/display"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="end"
        android:padding="16dp"
        android:text="0"
        android:textSize="36sp"
        android:textStyle="bold"
        android:layout_marginBottom="16dp"/>

    <GridLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:columnCount="4">

        <Button android:id="@+id/btnClear" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="C"/>
        <Button android:id="@+id/btnOpen" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="("/>
        <Button android:id="@+id/btnClose" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text=")"/>
        <Button android:id="@+id/btnBack" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="Del"/>

        <Button android:id="@+id/btn7" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="7"/>
        <Button android:id="@+id/btn8" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="8"/>
        <Button android:id="@+id/btn9" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="9"/>
        <Button android:id="@+id/btnDiv" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="/"/>

        <Button android:id="@+id/btn4" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="4"/>
        <Button android:id="@+id/btn5" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="5"/>
        <Button android:id="@+id/btn6" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="6"/>
        <Button android:id="@+id/btnMul" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="*"/>

        <Button android:id="@+id/btn1" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="1"/>
        <Button android:id="@+id/btn2" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="2"/>
        <Button android:id="@+id/btn3" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="3"/>
        <Button android:id="@+id/btnSub" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="-"/>

        <Button android:id="@+id/btn0" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="0"/>
        <Button android:id="@+id/btnDot" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="."/>
        <Button android:id="@+id/btnEquals" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="="/>
        <Button android:id="@+id/btnAdd" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="+"/>
    </GridLayout>
</LinearLayout>
''';

const _calcMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.widget.Button
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    private lateinit var display: TextView
    private var current = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
        display = findViewById(R.id.display)

        val buttons = mapOf(
            R.id.btn0 to "0", R.id.btn1 to "1", R.id.btn2 to "2",
            R.id.btn3 to "3", R.id.btn4 to "4", R.id.btn5 to "5",
            R.id.btn6 to "6", R.id.btn7 to "7", R.id.btn8 to "8",
            R.id.btn9 to "9", R.id.btnDot to ".",
            R.id.btnAdd to "+", R.id.btnSub to "-",
            R.id.btnMul to "*", R.id.btnDiv to "/",
            R.id.btnOpen to "(", R.id.btnClose to ")"
        )

        for ((id, value) in buttons) {
            findViewById<Button>(id).setOnClickListener { append(value) }
        }

        findViewById<Button>(R.id.btnClear).setOnClickListener {
            current = ""
            display.text = "0"
        }
        findViewById<Button>(R.id.btnEquals).setOnClickListener { calculate() }
        findViewById<Button>(R.id.btnBack).setOnClickListener {
            if (current.isNotEmpty()) {
                current = current.dropLast(1)
                display.text = current.ifEmpty { "0" }
            }
        }
    }

    private fun append(s: String) {
        current += s
        display.text = current
    }

    private fun calculate() {
        try {
            val result = eval(current)
            display.text = if (result == result.toLong().toDouble())
                result.toLong().toString() else String.format("%.6g", result)
            current = display.text.toString()
        } catch (e: Exception) {
            display.text = "Error"
            current = ""
        }
    }

    private fun eval(expr: String): Double {
        return object : Any() {
            var pos = -1; var ch = 0

            fun nextChar() { ch = if (++pos < expr.length) expr[pos].code else -1 }
            fun eat(c: Int): Boolean {
                while (ch == ' '.code) nextChar()
                if (ch == c) { nextChar(); return true }
                return false
            }
            fun parse(): Double {
                nextChar()
                val x = parseExpression()
                if (pos < expr.length) throw RuntimeException("Unexpected: ${expr[pos]}")
                return x
            }
            fun parseExpression(): Double {
                var x = parseTerm()
                while (true) {
                    if (eat('+'.code)) x += parseTerm()
                    else if (eat('-'.code)) x -= parseTerm()
                    else return x
                }
            }
            fun parseTerm(): Double {
                var x = parseFactor()
                while (true) {
                    if (eat('*'.code)) x *= parseFactor()
                    else if (eat('/'.code)) x /= parseFactor()
                    else return x
                }
            }
            fun parseFactor(): Double {
                if (eat('+'.code)) return parseFactor()
                if (eat('-'.code)) return -parseFactor()
                var x: Double
                val startPos = pos
                if (eat('('.code)) {
                    x = parseExpression()
                    eat(')'.code)
                } else if (ch in '0'.code..'9'.code || ch == '.'.code) {
                    while (ch in '0'.code..'9'.code || ch == '.'.code) nextChar()
                    x = expr.substring(startPos, pos).toDouble()
                } else {
                    throw RuntimeException("Unexpected: ${if (ch != -1) expr[pos] else 'EOF'}")
                }
                return x
            }
        }.parse()
    }
}
''';

// ─── Template: Quiz App ─────────────────────────────────────────────────


part of 'cubicapp_templates.dart';

const _todoLayoutXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp">

    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="My Tasks"
        android:textSize="24sp"
        android:textStyle="bold"
        android:layout_marginBottom="16dp"/>

    <EditText
        android:id="@+id/todoInput"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:hint="New task"
        android:layout_marginBottom="8dp"/>

    <Button
        android:id="@+id/addBtn"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Add Task"
        android:layout_marginBottom="16dp"/>

    <androidx.recyclerview.widget.RecyclerView
        android:id="@+id/todoList"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"/>
</LinearLayout>
''';

const _todoItemXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:orientation="horizontal"
    android:gravity="center_vertical"
    android:padding="12dp">

    <CheckBox
        android:id="@+id/todoCheck"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"/>

    <TextView
        android:id="@+id/todoText"
        android:layout_width="0dp"
        android:layout_weight="1"
        android:layout_height="wrap_content"
        android:textSize="16sp"/>
</LinearLayout>
''';

const _todoMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView

data class TodoItem(val text: String, var done: Boolean = false)

class MainActivity : AppCompatActivity() {
    private val items = mutableListOf<TodoItem>()
    private lateinit var adapter: TodoAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        val input = findViewById<EditText>(R.id.todoInput)
        val addBtn = findViewById<Button>(R.id.addBtn)
        val list = findViewById<RecyclerView>(R.id.todoList)

        adapter = TodoAdapter(items) { pos ->
            items[pos].done = !items[pos].done
            adapter.notifyItemChanged(pos)
        }
        list.layoutManager = LinearLayoutManager(this)
        list.adapter = adapter

        addBtn.setOnClickListener {
            val text = input.text?.toString()?.trim() ?: ""
            if (text.isNotEmpty()) {
                items.add(TodoItem(text))
                adapter.notifyItemInserted(items.size - 1)
                input.text?.clear()
            }
        }
    }
}

class TodoAdapter(
    private val items: List<TodoItem>,
    private val onToggle: (Int) -> Unit
) : RecyclerView.Adapter<TodoAdapter.VH>() {
    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val check: CheckBox = v.findViewById(R.id.todoCheck)
        val text: TextView = v.findViewById(R.id.todoText)
    }
    override fun onCreateViewHolder(p: ViewGroup, viewType: Int) =
        VH(LayoutInflater.from(p.context).inflate(R.layout.item_todo, p, false))
    override fun getItemCount() = items.size
    override fun onBindViewHolder(h: VH, pos: Int) {
        h.text.text = items[pos].text
        h.check.isChecked = items[pos].done
        h.itemView.setOnClickListener { onToggle(pos) }
    }
}
''';

// ─── Template: Calculator ───────────────────────────────────────────────


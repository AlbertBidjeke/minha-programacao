package br.pessoal.minha_programacao

import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextPaint
import java.io.File

/** A4 pages with selectable text. Only the reviewed, filtered fields cross the channel. */
object AgendaExport {
    fun write(dir: File, png: ByteArray?, pdf: Boolean, rows: List<String>?): File {
        dir.mkdirs()
        dir.listFiles()?.filter { it.lastModified() < System.currentTimeMillis()-86400000L }?.forEach { it.delete() }
        val file = File.createTempFile("Programacao-", if (pdf) ".pdf" else ".png", dir)
        if (!pdf) { file.writeBytes(requireNotNull(png)); return file }
        val doc = PdfDocument()
        try {
            if (rows != null) listing(doc,rows) else poster(doc,requireNotNull(png))
            file.outputStream().use { doc.writeTo(it) }
        } finally { doc.close() }
        return file
    }

    private fun poster(doc: PdfDocument, bytes: ByteArray) {
        val image = requireNotNull(BitmapFactory.decodeByteArray(bytes,0,bytes.size))
        try {
            val w = if (image.width>image.height) 842 else 595
            val h = maxOf(1,image.height*w/image.width)
            val page = doc.startPage(PdfDocument.PageInfo.Builder(w,h,1).create())
            try { page.canvas.drawBitmap(image,null,Rect(0,0,w,h),Paint(Paint.FILTER_BITMAP_FLAG)) }
            finally { doc.finishPage(page) }
        } finally { image.recycle() }
    }

    private fun listing(doc: PdfDocument, rows: List<String>) {
        val text = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize=13f; color=Color.rgb(24,39,59) }
        val heading = TextPaint(text).apply { typeface=Typeface.DEFAULT_BOLD; textSize=20f }
        val rule = Paint().apply { color=Color.rgb(200,214,221); strokeWidth=1f }
        var number = 0
        fun start(): PdfDocument.Page {
            val page=doc.startPage(PdfDocument.PageInfo.Builder(595,842,++number).create())
            page.canvas.drawText("Agenda",40f,52f,heading)
            page.canvas.drawText("Página $number",470f,52f,text)
            page.canvas.drawLine(40f,68f,555f,68f,rule)
            return page
        }
        var page=start()
        var y=86
        try {
            for (row in rows) {
                val layout=StaticLayout.Builder.obtain(row,0,row.length,text,515).setLineSpacing(3f,1f).build()
                if (y>86 && y+layout.height>800 && layout.height<=714) {
                    doc.finishPage(page); page=start(); y=86
                }
                var first=0
                while(first<layout.lineCount) {
                    val top=layout.getLineTop(first)
                    var end=first
                    while(end<layout.lineCount && y+layout.getLineBottom(end)-top<=800) end++
                    if(end==first) { doc.finishPage(page); page=start(); y=86; continue }
                    val height=layout.getLineBottom(end-1)-top
                    page.canvas.save()
                    page.canvas.clipRect(40,y,555,y+height)
                    page.canvas.translate(40f,(y-top).toFloat())
                    layout.draw(page.canvas)
                    page.canvas.restore()
                    y+=height
                    first=end
                }
                page.canvas.drawLine(40f,y+7f,555f,y+7f,rule)
                y+=18
            }
        } finally { doc.finishPage(page) }
    }
}

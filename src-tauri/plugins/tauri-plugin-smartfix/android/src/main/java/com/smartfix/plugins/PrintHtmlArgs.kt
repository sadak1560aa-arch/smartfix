package com.smartfix.plugins

import app.tauri.annotation.InvokeArg

@InvokeArg
class PrintHtmlArgs {
    lateinit var html: String
}

package com.smartfix.plugins

import app.tauri.annotation.InvokeArg

@InvokeArg
class SaveFileArgs {
    lateinit var name: String
    lateinit var mimeType: String
    lateinit var dataUrl: String
}

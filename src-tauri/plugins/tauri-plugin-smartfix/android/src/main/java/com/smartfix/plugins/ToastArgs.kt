package com.smartfix.plugins

import app.tauri.annotation.InvokeArg

@InvokeArg
class ToastArgs {
    lateinit var message: String
}

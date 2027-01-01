package com.smartfix.plugins

import app.tauri.annotation.InvokeArg

@InvokeArg
class PickFileArgs {
    lateinit var accept: String
}

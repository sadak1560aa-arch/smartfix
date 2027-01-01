use serde::de::DeserializeOwned;
use tauri::{
    plugin::{PluginApi, PluginHandle},
    AppHandle, Runtime, WebviewWindow,
};

use crate::{
    models::{PickFileRequest, PickedFile, PrintHtmlRequest, SaveFileRequest, ToastRequest},
    Result,
};

pub fn init<R: Runtime, C: DeserializeOwned>(
    _app: &AppHandle<R>,
    api: PluginApi<R, C>,
) -> Result<SmartFix<R>> {
    let handle = api
        .register_android_plugin("com.smartfix.plugins", "SmartFixPlugin")
        .map_err(|error| error.to_string())?;
    Ok(SmartFix(handle))
}

pub struct SmartFix<R: Runtime>(PluginHandle<R>);

impl<R: Runtime> SmartFix<R> {
    pub fn pick_file(
        &self,
        _window: &WebviewWindow<R>,
        payload: PickFileRequest,
    ) -> Result<Option<PickedFile>> {
        self.0
            .run_mobile_plugin("pickFile", payload)
            .map_err(|error| error.to_string())
    }

    pub fn print_html(&self, _window: &WebviewWindow<R>, payload: PrintHtmlRequest) -> Result<()> {
        self.0
            .run_mobile_plugin("printHtml", payload)
            .map_err(|error| error.to_string())
    }

    pub fn save_file(&self, _window: &WebviewWindow<R>, payload: SaveFileRequest) -> Result<()> {
        self.0
            .run_mobile_plugin("saveFile", payload)
            .map_err(|error| error.to_string())
    }

    pub fn toast(&self, _window: &WebviewWindow<R>, payload: ToastRequest) -> Result<()> {
        self.0
            .run_mobile_plugin("toast", payload)
            .map_err(|error| error.to_string())
    }
}

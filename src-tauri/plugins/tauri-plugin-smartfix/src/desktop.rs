use serde::de::DeserializeOwned;
use tauri::{plugin::PluginApi, AppHandle, Runtime, WebviewWindow};

use crate::{
    models::{PickFileRequest, PickedFile, PrintHtmlRequest, SaveFileRequest, ToastRequest},
    Result,
};

pub fn init<R: Runtime, C: DeserializeOwned>(
    app: &AppHandle<R>,
    _api: PluginApi<R, C>,
) -> Result<SmartFix<R>> {
    Ok(SmartFix(app.clone()))
}

pub struct SmartFix<R: Runtime>(AppHandle<R>);

impl<R: Runtime> SmartFix<R> {
    pub fn pick_file(
        &self,
        _window: &WebviewWindow<R>,
        payload: PickFileRequest,
    ) -> Result<Option<PickedFile>> {
        use base64::{engine::general_purpose::STANDARD, Engine as _};

        let extensions = payload
            .accept
            .split(',')
            .filter_map(|value| {
                let value = value.trim();
                if let Some(extension) = value.strip_prefix('.') {
                    return Some(extension.to_string());
                }
                match value {
                    "application/json" => Some("json".to_string()),
                    "text/csv" => Some("csv".to_string()),
                    "image/*" => Some("png,jpg,jpeg,gif,webp,bmp".to_string()),
                    _ => None,
                }
            })
            .flat_map(|value| value.split(',').map(str::to_string).collect::<Vec<_>>())
            .collect::<Vec<_>>();
        let dialog = rfd::FileDialog::new();
        let dialog = if extensions.is_empty() {
            dialog
        } else {
            dialog.add_filter("Accepted files", &extensions)
        };
        let selected = dialog.pick_file();
        let Some(path) = selected else {
            return Ok(None);
        };
        let bytes = std::fs::read(&path).map_err(|error| error.to_string())?;
        let name = path
            .file_name()
            .and_then(|name| name.to_str())
            .ok_or_else(|| "اسم الملف غير صالح".to_string())?
            .to_string();
        let mime_type = mime_guess::from_path(&path)
            .first_or_octet_stream()
            .essence_str()
            .to_string();
        let data_url = format!("data:{mime_type};base64,{}", STANDARD.encode(bytes));
        Ok(Some(PickedFile {
            name,
            mime_type,
            data_url,
        }))
    }

    pub fn print_html(&self, window: &WebviewWindow<R>, payload: PrintHtmlRequest) -> Result<()> {
        let html = serde_json::to_string(&payload.html).map_err(|error| error.to_string())?;
        window.eval(&format!(
            r#"(() => {{
                const oldFrame = document.getElementById("__smartfix_print_frame");
                if (oldFrame) oldFrame.remove();
                const frame = document.createElement("iframe");
                frame.id = "__smartfix_print_frame";
                frame.style.cssText = "position:fixed;left:0;top:0;width:100%;height:100%;border:0;z-index:2147483647;background:white";
                document.body.appendChild(frame);
                frame.onload = () => {{
                    frame.contentWindow.focus();
                    frame.contentWindow.print();
                    setTimeout(() => frame.remove(), 60000);
                }};
                frame.srcdoc = {html};
            }})()"#
        )).map_err(|error| error.to_string())
    }

    pub fn save_file(&self, _window: &WebviewWindow<R>, payload: SaveFileRequest) -> Result<()> {
        use base64::{engine::general_purpose::STANDARD, Engine as _};

        let header_end = payload
            .data_url
            .find(',')
            .ok_or_else(|| "بيانات الملف غير صالحة".to_string())?;
        if !payload.data_url[..header_end].contains(";base64") {
            return Err("بيانات الملف غير مشفرة بصيغة base64".to_string());
        }
        let bytes = STANDARD
            .decode(&payload.data_url[header_end + 1..])
            .map_err(|error| error.to_string())?;
        let file_name = std::path::Path::new(&payload.name)
            .file_name()
            .and_then(|name| name.to_str())
            .filter(|name| !name.is_empty())
            .ok_or_else(|| "اسم الملف غير صالح".to_string())?;

        let path = rfd::FileDialog::new().set_file_name(file_name).save_file();
        if let Some(path) = path {
            std::fs::write(path, bytes).map_err(|error| error.to_string())?;
        }
        Ok(())
    }

    pub fn toast(&self, window: &WebviewWindow<R>, payload: ToastRequest) -> Result<()> {
        let message = serde_json::to_string(&payload.message).map_err(|error| error.to_string())?;
        window
            .eval(&format!("window.alert({message})"))
            .map_err(|error| error.to_string())
    }
}

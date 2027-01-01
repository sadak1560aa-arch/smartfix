use tauri::{command, Runtime, State, WebviewWindow};

use crate::{
    models::{PickFileRequest, PickedFile, PrintHtmlRequest, SaveFileRequest, ToastRequest},
    Result,
};

#[command(rename_all = "camelCase")]
pub(crate) async fn print_html<R: Runtime>(
    window: WebviewWindow<R>,
    smartfix: State<'_, crate::SmartFix<R>>,
    html: String,
) -> Result<()> {
    smartfix.print_html(&window, PrintHtmlRequest { html })
}

#[command(rename_all = "camelCase")]
pub(crate) async fn save_file<R: Runtime>(
    window: WebviewWindow<R>,
    smartfix: State<'_, crate::SmartFix<R>>,
    name: String,
    mime_type: String,
    data_url: String,
) -> Result<()> {
    smartfix.save_file(
        &window,
        SaveFileRequest {
            name,
            mime_type,
            data_url,
        },
    )
}

#[command(rename_all = "camelCase")]
pub(crate) async fn toast<R: Runtime>(
    window: WebviewWindow<R>,
    smartfix: State<'_, crate::SmartFix<R>>,
    message: String,
) -> Result<()> {
    smartfix.toast(&window, ToastRequest { message })
}

#[command(rename_all = "camelCase")]
pub(crate) async fn pick_file<R: Runtime>(
    window: WebviewWindow<R>,
    smartfix: State<'_, crate::SmartFix<R>>,
    accept: String,
) -> Result<Option<PickedFile>> {
    smartfix.pick_file(&window, PickFileRequest { accept })
}

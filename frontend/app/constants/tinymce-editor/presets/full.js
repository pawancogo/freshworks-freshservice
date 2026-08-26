/**
 * Generic TinyMCE editor configuration.
 * Module-specific configs (e.g. article.js) extend this and override as needed.
 * Components merge runtime values (contentCss, contentStyle) when using the config.
 */

const TINYMCE_EDITOR_CONFIG_BASE = {
	toolbarPreset: 'full',
	height: 300,
	maxWidth: 750
};

export {
	TINYMCE_EDITOR_CONFIG_BASE
};

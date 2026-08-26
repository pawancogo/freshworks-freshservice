import { TINYMCE_EDITOR_CONFIG_BASE } from 'freshservice/constants/tinymce-editor/presets/full';
import svgJar from 'freshservice/helpers/svg-jar';

const MAILTO_PREFIX = 'mailto:';
const SCHEME_REGEX = /^[a-zA-Z]+:/;

// Mirrors the Froala `commands.after 'linkInsert'` fix in froala-editor/article.js:
// if the dialog stored a href like `mailto:https://example.com` (address already
// carries a scheme), strip the redundant `mailto:` so the real scheme wins.
const postProcessArticleLinkAttributes = (attrs) => {
	const href = attrs?.href;
	if (typeof href !== 'string' || !href.startsWith(MAILTO_PREFIX)) return;
	const address = href.slice(MAILTO_PREFIX.length);
	if (SCHEME_REGEX.test(address)) {
		attrs.href = address;
	}
};

/**
 * TinyMCE config for solutions article form.
 * Extends base config with article-specific options (Writing Assistant, image upload, etc.)
 */
const TINYMCE_EDITOR_CONFIG_ARTICLE = {
	...TINYMCE_EDITOR_CONFIG_BASE,
	height: 600,
	maxWidth: '100%',
	imagesUploadUrl: '/solutions/inline_images',
	customToolbarItems: [
		{
			type: 'placeholder',
			name: 'writing-assistant',
			tooltip: 'Writing Assistant',
			icon: svgJar.compute(['freddy'], { width: 24, height: 24 }).string,
			placement: { mode: 'afterButton', button: 'bullist', leadingSeparator: true },
		}
	],
	tinymceInit: {
		link_attributes_postprocess: postProcessArticleLinkAttributes
	}
};

export {
	TINYMCE_EDITOR_CONFIG_ARTICLE
};

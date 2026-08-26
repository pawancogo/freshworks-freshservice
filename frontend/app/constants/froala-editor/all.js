import ENV from 'freshservice/config/environment';

const LIGHT_THEME_PALETTE_COLORS = [
	'#FFFFFF', '#FDF4F3', '#FFFCEA', '#FEFEE8', '#F5FAEB', '#EFFAF4', '#EFFAFC', '#EEF9FF', '#FBF4F9', '#F1F3FC',
	'#D6D9E1', '#FFD5D2', '#FEDEC8', '#F8E6A0', '#D3F1A7', '#47FBAF', '#C6EDFB', '#CCE0FF', '#FDD0EC', '#DFD8FD',
	'#8590A2', '#F87168', '#FEA362', '#F5CD47', '#6A9A23', '#22A06B', '#2898BD', '#1D7AFC', '#CD519D', '#8270DB',
	'#626F86', '#C9372C', '#C25100', '#CF9F02', '#5B7F24', '#1F845A', '#227D9B', '#0C66E4', '#AE4787', '#6E5DC6',
	'#44546F', '#AE2E24', '#A54800', '#946F00', '#4C6B1F', '#216E4E', '#206A83', '#0055CC', '#943D73', '#5E4DB2',
	'#172B4D', '#5D1F1A', '#702E00', '#533F04', '#37471F', '#164B35', '#164555', '#09326C', '#50253F', '#352C63',
	'#000000', '#3C100E', '#4E1B00', '#432605', 'REMOVE' 
]

const DARK_THEME_PALETTE_COLORS = [
	'#1A1A1A', '#31110D', '#3D3507', '#3D3D09', '#293512', '#143021', '#0F2E33', '#06283A', '#2B1425', '#101631',
	'#2F333D', '#4E0D09', '#55290B', '#705D15', '#4A691C', '#18B271', '#0F4255', '#092653', '#4E0C35', '#170C48',
	'#636D7C', '#992018', '#9F4D13', '#B18F1D', '#A4CD67', '#62CDA0', '#4DA9C7', '#1A66D0', '#A6407F', '#423390',
	'#7A8597', '#C34D44', '#EA8A45', '#E8BF3C', '#ADCD7C', '#77D1AC', '#66B4CE', '#2E77DD', '#AD5A8E', '#54469C',
	'#8B99B1', '#CB6058', '#ED9A5A', '#EECC67', '#B5D28B', '#89D0B2', '#78BAD0', '#3E86EA', '#B66E9B', '#6557A8',
	'#A1B6DA', '#D79A95', '#F1AF80', '#EFD897', '#C1D1A8', '#A3DBC3', '#9BCBDB', '#86AEE8', '#CCA1BB', '#9B93C6',
	'#E6E6E6', '#E3AFAC', '#F4B899', '#EECBA3', 'REMOVE'
]

const TEMPLATE_CURSOR_IMAGE_SELECTOR = '.fr-element.fr-view [rel="cursor"]';
const TEMPLATE_CURSOR_IMAGE = `<img id="cursor" width="0" height="0" rel="cursor" src="data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==" style="display: none;"></img>`;
const LARGE_IMAGE_ERROR = "Error : Image dimensions are larger than expected. Please send them as attachments instead.";

// Config with all options
const FROALA_TOOLBAR_OPTIONS_ALL = {
	fieldOptions: {

		events: {
			blur : function () { },
			focus: function () { }
		},

		// TODO: Need to remove the usage of 'solutions_text' class here
		//  and port appropriate styles from rails css files into ember css files
		editorClass: 'solutions_text froala-editor-container',

		placeholderText: 'fs.form.froala.placeholder',

		richText: true,

		attribution: false,

		imageUploadURL: (ENV.environment === 'development')
			? `${ENV.APP.hostURL}/api/_/solutions/inline_images`
			: '/api/_/solutions/inline_images',

		imageDefaultWidth: 'auto',

		requestWithCredentials: true,

		requestHeaders: {
			'X-CSRF-Token': window.USER_ATTRIBUTES?.meta?.csrf_token
				|| (document.getElementsByName("csrf-token")[0] && document.getElementsByName("csrf-token")[0].content)
		},

		quickInsertEnabled: false,

		charCounterCount: false,

		colorsStep: 10,

		colorsBackground: LIGHT_THEME_PALETTE_COLORS,

		colorsText: LIGHT_THEME_PALETTE_COLORS,

		colorsHEXInput: true,

		videoUpload: false,

		showShortcutToolbar: false, // Turned off by default after design confirmation. Will be enabled as necessary.

		paragraphFormat: {
			N         : 'Normal',
			H1        : 'Heading 1',
			H2        : 'Heading 2',
			H3        : 'Heading 3',
			H4        : 'Heading 4',
			BLOCKQUOTE: 'Quote'
		},

		// scrollableContainer: '#Pagearea.ember-application',

		// remove other insert links for google, facebook and froala
		linkList: [],

		linkInsertButtons: ['linkBack'],

		imageInsertButtons: ['imageUpload', 'imageByURL'],

		linkEditButtons: ['linkOpen', 'linkEdit', 'linkRemove'],

		imageEditButtons: [
			'imageRemove', 'imageSize', 'imageCaption',
			'imageLink', 'linkOpen', 'linkEdit', 'linkRemove', 'imageAlt'
		],

		videoEditButtons: ['videoRemove', 'videoAlign', 'videoSize'],

		height: 200,

		pasteDeniedAttrs: ['class', 'id'],

		lineBreakerTags: ['table', 'hr', 'form', 'dl', 'span.fr-video', 'pre'],

		imageMove: false,

		imageDefaultAlign: 'left',

		focusOnMarker: true,

		pasteDeniedStyleProps: [
			'background', 'background-color', 'margin-top', 'margin-right', 'word-spacing',
			'float', 'outline', 'font-style', 'vertical-align', 'text-rendering', 'font-variant',
			'letter-spacing', 'orphans', 'text-transform', 'white-space', 'widows',
			'-webkit-text-stroke-width', 'display', 'position', 'overflow', 'text-overflow',
			'text-decoration', 'font-variant-ligatures', 'font-variant-caps'
		],

		htmlRemoveTags: ['script', 'style', 'base'],

		htmlAllowedTags: [
			'a', 'abbr', 'address', 'area', 'article', 'aside', 'audio',
			'b', 'base', 'bdi', 'bdo', 'blockquote', 'br', 'button',
			'canvas', 'caption', 'cite', 'code', 'col', 'colgroup',
			'datalist', 'dd', 'del', 'details', 'dfn', 'dialog', 'div', 'dl', 'dt',
			'em', 'embed',
			'font', 'fieldset', 'figcaption', 'figure', 'footer', 'form',
			'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hgroup', 'hr',
			'i', 'iframe', 'img', 'input', 'ins',
			'kbd', 'keygen',
			'label', 'legend', 'li', 'link',
			'main', 'map', 'mark', 'menu', 'menuitem', 'meter',
			'nav', 'noscript',
			'object', 'ol', 'optgroup', 'option', 'output',
			'p', 'param', 'pre', 'progress',
			'queue',
			'rp', 'rt', 'ruby',
			's', 'samp', 'script', 'style', 'section', 'select', 'small', 'source', 'span', 'strike', 'strong', 'sub', 'summary', 'sup',
			'table', 'tbody', 'td', 'textarea', 'tfoot', 'th', 'thead', 'time', 'title', 'tr', 'track',
			'u', 'ul',
			'var', 'video',
			'wbr'
		],

		htmlAllowedAttrs: [
			'accept', 'accept-charset', 'accesskey', 'action', 'align', 'allowfullscreen',
			'allowtransparency', 'alt', 'async', 'autocomplete', 'autofocus', 'autoplay', 'autosave',
			'background', 'bgcolor', 'border',
			'charset', 'cellpadding', 'cellspacing', 'checked', 'cite', 'class', 'color', 'cols',
			'colspan', 'content', 'contenteditable', 'contextmenu', 'controls', 'coords',
			'data-.*', 'datetime', 'default', 'defer', 'dir', 'dirname', 'disabled', 'download', 'draggable', 'dropzone',
			'enctype',
			'for', 'form', 'formaction', 'frameborder',
			'headers', 'height', 'hidden', 'high', 'href', 'hreflang', 'http-equiv',
			'icon', 'id', 'ismap', 'itemprop',
			'keytype', 'kind', 'label',
			'lang', 'language', 'list', 'loop', 'low',
			'max', 'maxlength', 'media', 'method', 'min', 'mozallowfullscreen', 'multiple', 'muted',
			'name', 'novalidate',
			'open', 'optimum',
			'pattern', 'ping', 'placeholder', 'playsinline', 'poster', 'preload', 'pubdate',
			'radiogroup', 'readonly', 'rel', 'required', 'reversed', 'rows', 'rowspan',
			'sandbox', 'scope', 'scoped', 'scrolling', 'seamless', 'selected', 'shape', 'size', 'sizes', 'span',
			'src', 'srcdoc', 'srclang', 'srcset', 'start', 'step', 'summary', 'spellcheck', 'style',
			'tabindex', 'target', 'title', 'type', 'translate',
			'usemap',
			'value', 'valign',
			'webkitallowfullscreen', 'width', 'wrap',
			'code-brush', 'face'
		],

		tabSpaces: 4,

		tableInsertHelper: false,

		codeViewKeepActiveButtons: ['fullscreen'],

		pasteAllowedStyleProps: ['.*'],

		pasteDeniedTags: ['meta'], // By default, it is ["colgroup", "col", "meta"]. In order to get proper table layout when copied from Excel, removing the "colgroup" and "col" tags from it.

		wordPasteTableFullWidth: false, // To avoid full width to table when pasting from Excel

		wordPasteModal: false, // To skip showing keep formatting popup while pasting from word and keeps formatting by default.

		fontFamily: {
			"'Andale Mono', AndaleMono, monospace" : 'Andale Mono',
			'Arial,Helvetica,sans-serif'           : 'Arial',
			"'Arial Black',Gadget,sans-serif"      : 'Arial Black',
			"'Book Antiqua', Georgia, serif"       : 'Book Antiqua',
			"'Comic Sans MS', cursive, sans-serif" : 'Comic Sans MS',
			"'Courier New', Courier, monospace"    : 'Courier New',
			'Georgia,serif'                        : 'Georgia',
			'Helvetica,sans-serif'                 : 'Helvetica',
			'Helvetica Neue'                       : 'Helvetica Neue',
			'Impact,Charcoal,sans-serif'           : 'Impact',
			'Symbol'                               : 'Symbol',
			'Tahoma,Geneva,sans-serif'             : 'Tahoma',
			"'Trebuchet MS', Helvetica, sans-serif": 'Trebuchet MS',
			"'Times New Roman',Times,serif"        : 'Times New Roman',
			'Terminal, monospace'                  : 'Terminal',
			'Verdana,Geneva,sans-serif'            : 'Verdana',
			'Windings'                             : 'Windings',
			'Webdings'                             : 'Webdings'
		},

		toolbarButtons: [
			'paragraphFormat', 'fontFamily', 'fontSize', 'textColor',
			'backgroundColor', 'color', 'bold', 'strikeThrough',
			'italic', 'underline', 'align', 'formatOL', 'formatUL',
			'outdent', 'indent', 'insertLink', 'insertTable',
			'insertImage', 'insertVideo', 'insertHR',
			'clearFormatting', 'codeInsert', 'html'
		]
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_ALL,
	TEMPLATE_CURSOR_IMAGE_SELECTOR,
	TEMPLATE_CURSOR_IMAGE,
	LARGE_IMAGE_ERROR,
	LIGHT_THEME_PALETTE_COLORS,
	DARK_THEME_PALETTE_COLORS
}

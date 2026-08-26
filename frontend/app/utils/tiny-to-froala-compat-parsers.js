/**
 * DOM transforms that convert TinyMCE-authored HTML into
 * Froala-compatible markup inside the Froala editor.
 */

/**
 * Creates a Froala-compatible video wrapper span for an iframe.
 * Maps the parent's text-align to Froala alignment classes without
 * mutating the parent — callers handle clearing text-align after all
 * siblings are processed.
 */
const createFroalaVideoWrapper = (parent) => {
	const wrapper = document.createElement('span');
	wrapper.className = 'fr-video fr-deletable fr-draggable';
	wrapper.setAttribute('contenteditable', 'false');

	if (parent) {
		const textAlign = parent.style.textAlign;
		if (textAlign === 'center') {
			wrapper.classList.add('fr-fvc', 'fr-dvb');
		} else if (textAlign === 'right') {
			wrapper.classList.add('fr-fvr', 'fr-dvb');
		}
	}

	return wrapper;
};

/**
 * Converts TinyMCE video embeds to Froala's native format so videos
 * become resizable/deletable inside the Froala editor.
 *
 * Handles two TinyMCE formats:
 * 1. Premium media embed: <div data-ephox-embed-iri="URL"><div><iframe></iframe></div></div>
 * 2. Standard media plugin: bare <iframe> not already inside span.fr-video
 *
 * Both become: <span class="fr-video fr-deletable fr-draggable" contenteditable="false"><iframe></iframe></span>
 */
const convertTinyMceVideos = (editorEl) => {
	if (!editorEl) return;

	const alignedParents = new Set();

	const embedDivs = editorEl.querySelectorAll('div[data-ephox-embed-iri]');
	for (const embedDiv of embedDivs) {
		const iframe = embedDiv.querySelector('iframe');
		if (!iframe) continue;

		const parent = embedDiv.parentElement;
		if (parent?.style.textAlign) alignedParents.add(parent);

		const wrapper = createFroalaVideoWrapper(parent);
		embedDiv.parentNode.insertBefore(wrapper, embedDiv);
		wrapper.appendChild(iframe);
		embedDiv.remove();
	}

	const iframes = editorEl.querySelectorAll('iframe');
	for (const iframe of iframes) {
		if (iframe.closest('span.fr-video')) continue;

		const parent = iframe.parentElement;
		if (parent?.style.textAlign) alignedParents.add(parent);

		const wrapper = createFroalaVideoWrapper(parent);
		iframe.parentNode.insertBefore(wrapper, iframe);
		wrapper.appendChild(iframe);
	}

	for (const parent of alignedParents) {
		parent.style.removeProperty('text-align');
	}
};

/**
 * Converts TinyMCE code blocks to Froala's native format.
 * TinyMCE: <pre class="language-ruby"><code>...</code></pre>
 * Froala:  <pre rel="highlighter" data-code-brush="Ruby" code-brush="ruby" contenteditable="false">...</pre>
 */
const convertTinyMceCodeBlocks = (editorEl) => {
	if (!editorEl) return;

	const preElements = editorEl.querySelectorAll('pre[class*="language-"]');
	for (const pre of preElements) {
		if (pre.getAttribute('rel') === 'highlighter') continue;

		const classMatch = pre.className.match(/language-(\S+)/);
		if (!classMatch) continue;

		const langCode = classMatch[1];
		const langDisplay = langCode.charAt(0).toUpperCase() + langCode.slice(1);

		const codeEl = pre.querySelector('code');
		if (codeEl) {
			pre.textContent = codeEl.textContent;
		}

		pre.setAttribute('rel', 'highlighter');
		pre.setAttribute('data-code-brush', langDisplay);
		pre.setAttribute('code-brush', langCode);
		pre.setAttribute('contenteditable', 'false');
		pre.removeAttribute('class');
	}
};

/**
 * Converts tables with border="0" to Froala's fr-no-borders class
 * so Froala renders them as borderless tables.
 *
 * TinyMCE: <table border="0">...</table>
 * Froala:  <table class="fr-no-borders">...</table>
 */
const convertTinyMceTables = (editorEl) => {
	if (!editorEl) return;

	const tables = editorEl.querySelectorAll('table[border="0"]');
	for (const table of tables) {
		table.classList.add('fr-no-borders');
		table.removeAttribute('border');
	}
};

const TINYMCE_ALIGN_TO_FROALA = {
	'align-left': 'fr-fil',
	'align-center': 'fr-fic',
	'align-right': 'fr-fir',
};

/**
 * Derives a Froala alignment class from a TinyMCE figure's classes.
 * Falls back to 'fr-fic' (center) when no alignment class is found.
 */
const getFroalaAlignmentClass = (figure) => {
	for (const [tinyCls, froalaCls] of Object.entries(TINYMCE_ALIGN_TO_FROALA)) {
		if (figure.classList.contains(tinyCls)) return froalaCls;
	}
	return 'fr-fic';
};

/**
 * Converts TinyMCE figure-based images to Froala-compatible markup.
 *
 * With caption:
 *   TinyMCE: <figure class="image" style="width:300px"><img src="..."><figcaption>Caption</figcaption></figure>
 *   Froala:  <span class="fr-img-caption fr-fic fr-dib" style="width:300px" contenteditable="false">
 *              <span class="fr-img-wrap">
 *                <img src="...">
 *                <span class="fr-inner" contenteditable="true">Caption</span>
 *              </span>
 *            </span>
 *
 * Without caption the figure is unwrapped, leaving only the <img>.
 */
const convertTinyMceImageCaptions = (editorEl) => {
	if (!editorEl) return;

	const figures = editorEl.querySelectorAll('figure.image');
	for (const figure of figures) {
		const img = figure.querySelector('img');
		if (!img) continue;

		const figcaption = figure.querySelector('figcaption');

		if (!figcaption) {
			figure.parentNode.replaceChild(img, figure);
			continue;
		}

		const outerSpan = document.createElement('span');

		for (const attr of figure.attributes) {
			if (attr.name !== 'class') {
				outerSpan.setAttribute(attr.name, attr.value);
			}
		}

		const alignClass = getFroalaAlignmentClass(figure);
		outerSpan.className = `fr-img-caption ${alignClass} fr-dib`;
		outerSpan.setAttribute('contenteditable', 'false');

		const wrapSpan = document.createElement('span');
		wrapSpan.className = 'fr-img-wrap';
		wrapSpan.appendChild(img);

		const innerSpan = document.createElement('span');
		innerSpan.className = 'fr-inner';
		innerSpan.setAttribute('contenteditable', 'true');
		innerSpan.innerHTML = figcaption.innerHTML;

		wrapSpan.appendChild(innerSpan);
		outerSpan.appendChild(wrapSpan);

		figure.parentNode.replaceChild(outerSpan, figure);
	}
};

// --- Content origin detection (Froala ↔ TinyMCE optimization) ---

const CONTENT_ORIGIN_ATTR_REGEX = /\s+data-content-editor="[^"]*"/g;
const CONTENT_ORIGIN_VALUE_REGEX = /data-content-editor="(\w+)"/;

/**
 * Detects which editor last saved the content by reading the
 * `data-content-editor` attribute. Returns 'froala' by default.
 */
const detectContentOrigin = (html) => {
	if (!html) return 'froala';
	const match = html.match(CONTENT_ORIGIN_VALUE_REGEX);
	if (match?.[1] === 'tinymce') return 'tinymce';
	if (match?.[1] === 'froala') return 'froala';
	return 'froala';
};

/**
 * Removes the `data-content-editor` attribute from the first element
 * in the live DOM so the marker doesn't persist in the editing area.
 */
const stripContentOriginMarkerFromDOM = (el) => {
	if (!el) return;
	const marked = el.querySelector('[data-content-editor]');
	if (marked) marked.removeAttribute('data-content-editor');
};

/**
 * Stamps `data-content-editor="<editor>"` on the first HTML element.
 * Strips existing markers first to avoid duplicates.
 */
const stampContentOrigin = (html, editor) => {
	if (!html) return html;
	const attr = `data-content-editor="${editor}"`;
	const cleaned = html.includes('data-content-editor')
		? html.replace(CONTENT_ORIGIN_ATTR_REGEX, '')
		: html;
	return cleaned.replace(
		/<([a-zA-Z]\w*)/,
		`<$1 ${attr}`
	);
};

/**
 * String-in/string-out wrapper: converts TinyMCE-authored HTML into
 * Froala-compatible markup. Use this when inserting external content
 * (e.g. solution articles) into a Froala editor — the snippet is
 * converted before insertion so the editor DOM stays clean.
 */
const convertTinyMceHtmlToFroala = (html) => {
	if (!html) return html;
	const tempEl = document.createElement('div');
	tempEl.innerHTML = html;
	stripContentOriginMarkerFromDOM(tempEl);
	convertTinyMceVideos(tempEl);
	convertTinyMceCodeBlocks(tempEl);
	convertTinyMceTables(tempEl);
	convertTinyMceImageCaptions(tempEl);
	return tempEl.innerHTML;
};

export {
	convertTinyMceVideos,
	convertTinyMceCodeBlocks,
	convertTinyMceTables,
	convertTinyMceImageCaptions,
	convertTinyMceHtmlToFroala,
	detectContentOrigin,
	stampContentOrigin,
	stripContentOriginMarkerFromDOM,
}

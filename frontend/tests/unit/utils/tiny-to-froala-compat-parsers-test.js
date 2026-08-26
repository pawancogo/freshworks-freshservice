import { module, test } from 'qunit';
import {
	convertTinyMceVideos,
	convertTinyMceCodeBlocks,
	convertTinyMceTables,
	convertTinyMceImageCaptions,
	convertTinyMceHtmlToFroala,
	detectContentOrigin,
	stampContentOrigin,
	stripContentOriginMarkerFromDOM,
} from 'freshservice/utils/tiny-to-froala-compat-parsers';

module('Unit | Utility | tiny-to-froala-compat-parsers', function () {
	test('convertTinyMceVideos is a no-op when editorEl is missing', function (assert) {
		assert.expect(0);
		convertTinyMceVideos(null);
		convertTinyMceVideos(undefined);
	});

	test('convertTinyMceVideos wraps ephox embed iframe and removes embed div', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = `
			<div>
				<div data-ephox-embed-iri="https://video.example/v/1">
					<div><iframe src="https://video.example/embed/1"></iframe></div>
				</div>
			</div>
		`;

		convertTinyMceVideos(editorEl);

		assert.notOk(editorEl.querySelector('div[data-ephox-embed-iri]'), 'ephox wrapper removed');
		const wrapper = editorEl.querySelector('span.fr-video');
		assert.ok(wrapper, 'fr-video span inserted');
		assert.ok(wrapper.querySelector('iframe[src="https://video.example/embed/1"]'), 'iframe preserved');
	});

	test('convertTinyMceVideos applies center alignment classes when parent has text-align center', function (assert) {
		const editorEl = document.createElement('div');
		const outer = document.createElement('div');
		outer.style.textAlign = 'center';
		outer.innerHTML = `
			<div data-ephox-embed-iri="x">
				<div><iframe></iframe></div>
			</div>
		`;
		editorEl.appendChild(outer);

		convertTinyMceVideos(editorEl);

		const wrapper = editorEl.querySelector('span.fr-video');
		assert.ok(wrapper.classList.contains('fr-fvc'), 'center video classes');
		assert.ok(wrapper.classList.contains('fr-dvb'));
		assert.strictEqual(outer.style.textAlign, '', 'text-align cleared from parent');
	});

	test('convertTinyMceVideos applies right alignment classes when parent has text-align right', function (assert) {
		const editorEl = document.createElement('div');
		const outer = document.createElement('div');
		outer.style.textAlign = 'right';
		outer.innerHTML = `
			<div data-ephox-embed-iri="x">
				<div><iframe></iframe></div>
			</div>
		`;
		editorEl.appendChild(outer);

		convertTinyMceVideos(editorEl);

		const wrapper = editorEl.querySelector('span.fr-video');
		assert.ok(wrapper.classList.contains('fr-fvr'), 'right video classes');
		assert.strictEqual(outer.style.textAlign, '');
	});

	test('convertTinyMceVideos applies alignment to all sibling iframes sharing the same parent', function (assert) {
		const editorEl = document.createElement('div');
		const outer = document.createElement('div');
		outer.style.textAlign = 'center';
		outer.innerHTML = `
			<iframe src="https://v1"></iframe>
			<iframe src="https://v2"></iframe>
		`;
		editorEl.appendChild(outer);

		convertTinyMceVideos(editorEl);

		const wrappers = editorEl.querySelectorAll('span.fr-video');
		assert.strictEqual(wrappers.length, 2, 'both iframes wrapped');
		assert.ok(wrappers[0].classList.contains('fr-fvc'), 'first gets center class');
		assert.ok(wrappers[1].classList.contains('fr-fvc'), 'second gets center class');
		assert.strictEqual(outer.style.textAlign, '', 'text-align cleared after all processed');
	});

	test('convertTinyMceVideos skips ephox block without iframe', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = '<div data-ephox-embed-iri="x"><span>no iframe</span></div>';

		convertTinyMceVideos(editorEl);

		assert.ok(editorEl.querySelector('div[data-ephox-embed-iri]'), 'ephox div kept when no iframe');
	});

	test('convertTinyMceVideos wraps bare iframe not already in fr-video', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = '<p><iframe src="about:blank"></iframe></p>';

		convertTinyMceVideos(editorEl);

		const wrapper = editorEl.querySelector('span.fr-video');
		assert.ok(wrapper);
		assert.ok(wrapper.querySelector('iframe[src="about:blank"]'));
	});

	test('convertTinyMceVideos does not double-wrap iframe inside span.fr-video', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML =
			'<span class="fr-video"><iframe src="about:blank"></iframe></span>';

		convertTinyMceVideos(editorEl);

		assert.strictEqual(editorEl.querySelectorAll('span.fr-video').length, 1);
	});

	test('convertTinyMceCodeBlocks is a no-op when editorEl is missing', function (assert) {
		assert.expect(0);
		convertTinyMceCodeBlocks(null);
	});

	test('convertTinyMceCodeBlocks converts TinyMCE pre.language-* to Froala highlighter pre', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML =
			'<pre class="language-ruby"><code>puts 1</code></pre>';

		convertTinyMceCodeBlocks(editorEl);

		const pre = editorEl.querySelector('pre');
		assert.strictEqual(pre.getAttribute('rel'), 'highlighter');
		assert.strictEqual(pre.getAttribute('data-code-brush'), 'Ruby');
		assert.strictEqual(pre.getAttribute('code-brush'), 'ruby');
		assert.strictEqual(pre.getAttribute('contenteditable'), 'false');
		assert.notOk(pre.hasAttribute('class'));
		assert.strictEqual(pre.textContent.trim(), 'puts 1');
	});

	test('convertTinyMceCodeBlocks preserves indentation and blank lines', function (assert) {
		const editorEl = document.createElement('div');
		const code = 'def hello\n  if true\n    puts "hi"\n\n  end\nend';
		editorEl.innerHTML =
			`<pre class="language-ruby"><code>${code}</code></pre>`;

		convertTinyMceCodeBlocks(editorEl);

		const pre = editorEl.querySelector('pre');
		assert.strictEqual(pre.textContent, code, 'indentation and blank lines preserved');
	});

	test('convertTinyMceCodeBlocks skips pre that already has rel=highlighter', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML =
			'<pre class="language-js" rel="highlighter"><code>x</code></pre>';

		convertTinyMceCodeBlocks(editorEl);

		const pre = editorEl.querySelector('pre');
		assert.ok(pre.className.includes('language-js'), 'class untouched when already highlighter');
	});

	test('convertTinyMceCodeBlocks skips pre without language-* class match', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = '<pre class="plain"><code>x</code></pre>';

		convertTinyMceCodeBlocks(editorEl);

		assert.strictEqual(editorEl.querySelector('pre').getAttribute('rel'), null);
	});

	test('convertTinyMceCodeBlocks skips pre when class has language- substring but regex has no lang code', function (assert) {
		const editorEl = document.createElement('div');
		// Matches pre[class*="language-"] but /language-(\S+)/ gets no capture (language- with nothing after)
		editorEl.innerHTML = '<pre class="language-"><code>x</code></pre>';

		convertTinyMceCodeBlocks(editorEl);

		const pre = editorEl.querySelector('pre');
		assert.strictEqual(pre.getAttribute('rel'), null);
		assert.ok(pre.className.includes('language-'), 'pre unchanged when classMatch is null');
	});

	test('convertTinyMceTables is a no-op when editorEl is missing', function (assert) {
		assert.expect(0);
		convertTinyMceTables(null);
	});

	test('convertTinyMceTables adds fr-no-borders and removes border attribute', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = '<table border="0"><tr><td>a</td></tr></table>';

		convertTinyMceTables(editorEl);

		const table = editorEl.querySelector('table');
		assert.ok(table.classList.contains('fr-no-borders'));
		assert.notOk(table.hasAttribute('border'));
	});

	test('convertTinyMceImageCaptions is a no-op when editorEl is missing', function (assert) {
		assert.expect(0);
		convertTinyMceImageCaptions(null);
	});

	test('convertTinyMceImageCaptions replaces figure.image with Froala caption structure', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = `
			<figure class="image">
				<img src="https://example.com/a.png" alt="a">
				<figcaption>My caption</figcaption>
			</figure>
		`;

		convertTinyMceImageCaptions(editorEl);

		assert.notOk(editorEl.querySelector('figure'));
		const outer = editorEl.querySelector('span.fr-img-caption');
		assert.ok(outer);
		assert.ok(outer.classList.contains('fr-fic'), 'defaults to center alignment');
		assert.ok(outer.classList.contains('fr-dib'));
		assert.strictEqual(outer.getAttribute('contenteditable'), 'false');
		assert.ok(outer.querySelector('span.fr-img-wrap img[src="https://example.com/a.png"]'));
		const inner = outer.querySelector('span.fr-inner');
		assert.strictEqual(inner.innerHTML, 'My caption');
		assert.strictEqual(inner.getAttribute('contenteditable'), 'true');
	});

	test('convertTinyMceImageCaptions maps TinyMCE alignment classes to Froala equivalents', function (assert) {
		assert.expect(6);
		const cases = [
			{ tinyCls: 'align-left', froalaCls: 'fr-fil' },
			{ tinyCls: 'align-center', froalaCls: 'fr-fic' },
			{ tinyCls: 'align-right', froalaCls: 'fr-fir' },
		];

		for (const { tinyCls, froalaCls } of cases) {
			const editorEl = document.createElement('div');
			editorEl.innerHTML =
				`<figure class="image ${tinyCls}"><img src="x"><figcaption>c</figcaption></figure>`;

			convertTinyMceImageCaptions(editorEl);

			const outer = editorEl.querySelector('span.fr-img-caption');
			assert.ok(outer.classList.contains(froalaCls), `${tinyCls} maps to ${froalaCls}`);
			assert.notOk(outer.classList.contains('image'), 'TinyMCE class not carried over');
		}
	});

	test('convertTinyMceImageCaptions preserves inline styles and data attributes from figure', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML =
			'<figure class="image" style="width:300px" data-custom="val"><img src="x"><figcaption>c</figcaption></figure>';

		convertTinyMceImageCaptions(editorEl);

		const outer = editorEl.querySelector('span.fr-img-caption');
		assert.strictEqual(outer.style.width, '300px', 'inline style preserved');
		assert.strictEqual(outer.getAttribute('data-custom'), 'val', 'data attribute preserved');
	});

	test('convertTinyMceImageCaptions unwraps image when figcaption is missing', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML =
			'<figure class="image"><img src="https://example.com/b.png"></figure>';

		convertTinyMceImageCaptions(editorEl);

		assert.notOk(editorEl.querySelector('figure'), 'figure removed');
		assert.notOk(editorEl.querySelector('span.fr-img-caption'), 'no caption wrapper created');
		assert.ok(editorEl.querySelector('img[src="https://example.com/b.png"]'), 'image preserved');
	});

	test('convertTinyMceImageCaptions skips figure.image without img', function (assert) {
		const editorEl = document.createElement('div');
		editorEl.innerHTML = '<figure class="image"><figcaption>only</figcaption></figure>';

		convertTinyMceImageCaptions(editorEl);

		assert.ok(editorEl.querySelector('figure.image'));
	});

	test('detectContentOrigin returns froala for falsy html', function (assert) {
		assert.strictEqual(detectContentOrigin(''), 'froala');
		assert.strictEqual(detectContentOrigin(null), 'froala');
		assert.strictEqual(detectContentOrigin(undefined), 'froala');
	});

	test('detectContentOrigin returns tinymce or froala when marker is present', function (assert) {
		assert.strictEqual(
			detectContentOrigin('<p data-content-editor="tinymce">x</p>'),
			'tinymce'
		);
		assert.strictEqual(
			detectContentOrigin('<div data-content-editor="froala"></div>'),
			'froala'
		);
	});

	test('detectContentOrigin returns froala when no marker (legacy content)', function (assert) {
		assert.strictEqual(detectContentOrigin('<p>plain</p>'), 'froala');
	});

	test('stripContentOriginMarkerFromDOM is a no-op when el is missing', function (assert) {
		assert.expect(0);
		stripContentOriginMarkerFromDOM(null);
		stripContentOriginMarkerFromDOM(undefined);
	});

	test('stripContentOriginMarkerFromDOM removes data-content-editor from first marked descendant', function (assert) {
		const el = document.createElement('div');
		el.innerHTML = '<p data-content-editor="tinymce">x</p>';

		stripContentOriginMarkerFromDOM(el);

		assert.notOk(el.querySelector('[data-content-editor]'));
	});

	test('stampContentOrigin returns falsy html unchanged', function (assert) {
		assert.strictEqual(stampContentOrigin('', 'froala'), '');
		assert.strictEqual(stampContentOrigin(null, 'froala'), null);
		assert.strictEqual(stampContentOrigin(undefined, 'froala'), undefined);
	});

	test('stampContentOrigin stamps first tag and strips existing markers before re-stamping', function (assert) {
		assert.strictEqual(
			stampContentOrigin('<p>hi</p>', 'tinymce'),
			'<p data-content-editor="tinymce">hi</p>'
		);
		const withDup =
			'<p data-content-editor="tinymce">x</p><p data-content-editor="froala">y</p>';
		const stamped = stampContentOrigin(withDup, 'froala');
		assert.ok(stamped.includes('data-content-editor="froala"'));
		assert.notOk(stamped.includes('data-content-editor="tinymce"'));
		assert.strictEqual(
			(stamped.match(/data-content-editor/g) || []).length,
			1,
			'duplicate markers stripped; single stamp on first tag'
		);
	});

	test('convertTinyMceHtmlToFroala returns input when html is falsy', function (assert) {
		assert.strictEqual(convertTinyMceHtmlToFroala(''), '');
		assert.strictEqual(convertTinyMceHtmlToFroala(null), null);
		assert.strictEqual(convertTinyMceHtmlToFroala(undefined), undefined);
	});

	test('convertTinyMceHtmlToFroala runs full conversion pipeline on a string', function (assert) {
		const html = `
			<p data-content-editor="tinymce">ignore marker in pipeline</p>
			<table border="0"><tr><td>t</td></tr></table>
			<pre class="language-js"><code>ok()</code></pre>
			<figure class="image"><img src="https://ex/img.png"><figcaption>c</figcaption></figure>
			<p><iframe src="https://embed"></iframe></p>
		`;
		const out = convertTinyMceHtmlToFroala(html);

		assert.ok(out.includes('fr-no-borders'), 'table converted');
		assert.ok(out.includes('rel="highlighter"'), 'code block converted');
		assert.ok(out.includes('fr-img-caption'), 'figure converted');
		assert.ok(out.includes('fr-video'), 'iframe wrapped');
		assert.notOk(out.includes('data-content-editor'), 'origin marker stripped from DOM');
	});
});

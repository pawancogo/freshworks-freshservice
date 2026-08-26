/* replace absolute background image urls with relative urls and remove file hash
	to check and set thumbnails in the portal editor
	e.g. https://assets14.freshgenie.com/assets/portal_v2/hero-right-c9436a67e35f1b48ad07c25448a409ee00b51f5423f36b41c7976c08077f61fd.svg --> /assets/portal_v2/hero-right.svg */
function getAdjustedImageUrl(imageUrl) {
	return imageUrl.replaceAll(/https?:\/\/(.*?)\//g, '/').replaceAll(/-([^-][a-f0-9])+(?=\.)/g, '');
}

function isSameImage(imageUrl1, imageUrl2) {
	return getAdjustedImageUrl(imageUrl1) === getAdjustedImageUrl(imageUrl2);
}

function removePixel(element){
	return parseInt(element.replace('px',''));
}


async function dynamicImportMirror(flashMessageService, intlService) {
	if(window.DesignerCodeEditor) return;

	const mirrorImports = [
		import('codemirror'),
		import('codemirror/mode/handlebars/handlebars'),
		import("codemirror/mode/xml/xml"),
		import('codemirror/mode/css/css'),
		import("codemirror/addon/fold/xml-fold"),
		import("codemirror/addon/edit/closebrackets"),
		import("codemirror/addon/edit/closetag"),
		import("codemirror/addon/edit/matchbrackets"),
		import("codemirror/addon/edit/matchtags"),
		import("codemirror/addon/display/fullscreen")
	]


	let mirrorModules = await Promise.all(mirrorImports).catch((error) => {
		/* eslint-disable no-console */
		console.error(error, 'unable to dynamic import code-mirror modules');
		flashMessageService?.danger(intlService.t('fs.errors.something_went_wrong'));
	});

	if(mirrorModules) window.DesignerCodeEditor = mirrorModules.shift().default;

}

async function dynamicLoadScript(sourceUrl){
	return new Promise((resolve, reject)=>{
			if (document.querySelector(`head > script[src="${sourceUrl}"]`))
					return resolve(true);

			const script = document.createElement("script");
			script.src = sourceUrl
			script.async = true
			document.head.appendChild(script)
			script.onload = () => resolve(true);
			script.onerror = reject
	})
}

export { isSameImage, removePixel, dynamicImportMirror, dynamicLoadScript };

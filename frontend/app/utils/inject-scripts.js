import { isEmpty, isPresent } from '@ember/utils';

export default function injectScripts(obj) {
	return new Promise((resolve, reject) => {
		let scriptDOM = document.getElementById(obj?.id);
		// if element is not present or id is not present in passed obj, add script to dom
		if(isEmpty(scriptDOM) || !isPresent(obj?.id)) {
			const script = document.createElement('script');

			Object.keys(obj).forEach(attr => script.setAttribute(attr, obj[attr]));

			script.type = 'text/javascript';
			script.async = true;
			script.onload = resolve;
			script.onerror = reject;
			document.getElementsByTagName('head')[0].appendChild(script);
		} else {
			resolve(true);
		}
	});
}

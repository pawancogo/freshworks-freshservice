/**
 * @param {*} transitionInfo -> current transition
 * @param {*} router -> service
 * Generating the url with three parameters:
 * -> routename
 * -> models (params) Recursively traverse the transition hierarchy until reaching the root transition with no params
 * -> queryparams
 */

const getURLFromTransitionInfo = (transitionInfo, router) => {
	let urlOptions = [transitionInfo.name],
		params = {},
		currentParamsTransitionInfo = transitionInfo;

	while (currentParamsTransitionInfo) {
		if (Object.keys(currentParamsTransitionInfo.params).length) {
			params = { ...params, ...currentParamsTransitionInfo.params };
		}
		currentParamsTransitionInfo = currentParamsTransitionInfo.parent;
	}
	let paramsValues = Object.values(params);
	if (paramsValues.length) {
		paramsValues.reverse();
		urlOptions.push(...paramsValues);
	}
	Object.keys(transitionInfo.queryParams).length &&
		urlOptions.push({ queryParams: transitionInfo.queryParams });
	return router.urlFor(...urlOptions);
};

/**
 * Performs PJAX navigation to a React route without full page reload
 * @param {string} reactPath - The React route path (e.g., 'admin/status-pages')
 */
const navigateToReactRoute = (reactPath) => {
	// Use PJAX transition for smooth navigation without page reload
	const link = document.createElement('a');
	const url = `/b/${reactPath}`;
	link.href = url;
	link.setAttribute('data-pjax', '#react-body-content');
	// The transition name must match the full route path for proper navigation
	link.setAttribute('data-modern-transition', JSON.stringify({ name: reactPath }));

	document.body.appendChild(link);
	link.click();

	// PJAX click handler is asynchronous and needs time to process the link
	setTimeout(() => {
		if (link.parentNode) {
			document.body.removeChild(link);
		}
	}, 100);
};

export { getURLFromTransitionInfo, navigateToReactRoute };

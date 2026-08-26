const tick = (timeout = 0) => {
	return new Promise(resolve => setTimeout(resolve, timeout));
};

// can use this to enable tracking api calls, which can be used on cases related to if api call is made or not
const setupMirageTracker = (server) => {
	server.pretender.handledRequests = [];

	server.pretender._handleRequest = server.pretender.handleRequest;
	server.pretender.handleRequest = function(request) {
		this.handledRequests.push(request);
		return this._handleRequest.apply(this, arguments);
	};
}

// Returns style object from style string
// @param styleStr  Ex: 'min-height: 200px; font-family: "arial black", sans-serif; font-size: 14px;'
const parseStyleString = (styleStr='') => {
	const styleArr = styleStr.split(';').filter(Boolean).map((s) => s.trim()); // Array  - ['min-height: 200px', 'font-family: "arial black", sans-serif', 'font-size: 16px']
	const styleObj = styleArr.reduce((obj, s) => {								 	  							// Object - { 'min-height': '200px', 'font-family': '"arial black", sans-serif', 'font-size': '16px' }
		const [name, value] = s.split(':');
		obj[name] = value.trim();
		return obj;
	}, {});
	return styleObj;
};

/**
 * Returns a Promise that resolves with the provided data after a specified delay. This method will be useful
 * for situations like simulating the Network latency.
 * @param {*} data - The data to be returned after a delay.
 * @param {number} delay - The delay duration in milliseconds.
 * @returns {Promise} A Promise that resolves with the provided data after the specified delay.
 */
const dataWithDelay = (data, delay) => {
	return new Promise(function(resolve) {
		setTimeout(() => resolve(data), delay);
	});
}
/**
 * This method removes additional whitespaces in between the text and trim it to single space. Also removes trailing spaces
 *@param {String} text - Pass the text in which whitespaces needs to be trimmed
 *@returns {String} - Returns trimmed String
 *Eg - Can be used to trim innerHTML of an element
 *Say text='<p>Test Content</p>               <p>Test</p> '
 * trimWhiteSpaces(text) -> '<p>Test Content</p> <p>Test</p>'
 */
const trimWhiteSpaces= (text) => {
	return text?.replace(/\s+/g, ' ').trim();
}

/**
 *
 * @param {string} name
 * @param {number} size
 * @param {string} type
 * @returns {Blob string}
 */
function createFile(name, size, type) {
  let content = [Array(size)];
  const file = new Blob(content, { type }); // NOTE: `Blob` constructor takes array of content as first argument
  file.name = name;
  return file;
}

export {
	tick,
	setupMirageTracker,
	parseStyleString,
	dataWithDelay,
	createFile,
  trimWhiteSpaces
};

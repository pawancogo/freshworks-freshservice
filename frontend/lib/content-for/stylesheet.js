/* eslint-disable */
(function() {
	//NOTE: The 'rootURL' will be serverd from the index.html page
	if (!document.getElementById('vendor-css')) {
		var vendorLink = document.createElement('link');

		vendorLink.id = 'vendor-css';
		vendorLink.rel = 'stylesheet';
		vendorLink.href = '/a/assets/vendor.css';
		vendorLink.className = "ltr";
		document.head.appendChild(vendorLink);
	}

	if (!document.getElementById('freshservice-css')) {
		var fsLink = document.createElement('link');

		fsLink.id = 'freshservice-css';
		fsLink.rel = 'stylesheet';
		fsLink.href = '/a/assets/freshservice.css';
		fsLink.className = "ltr";
		document.head.appendChild(fsLink);
	}

}());

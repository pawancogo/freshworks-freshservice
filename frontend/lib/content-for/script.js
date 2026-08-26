/* eslint-disable */
(function () {
	//NOTE: The 'rootURL' will be served from the index.html page
	if (!document.getElementById('vendor-js')) {
		var vendorScript = document.createElement('script');

		vendorScript.id = 'vendor-js';
		vendorScript.type = 'text/javascript';
		vendorScript.src = '/a/assets/vendor.js';

		if (vendorScript.readyState){
			vendorScript.onreadystatechange = function() {
				if (this.readyState == 'complete' || this.readyState == 'loaded') {
						vendorScript.onreadystatechange = null;
						fetchAppJS();
				}
			};
		}	else {
			vendorScript.onload = function() {
					fetchAppJS();
			}
		}
		document.body.appendChild(vendorScript);
	}

	function fetchAppJS() {
		// Note: freshservice-*.js will be a gzipped file
		if (!document.getElementById('freshservice-js')) {
			var fsScript = document.createElement('script');

			fsScript.id = 'freshservice-js';
			fsScript.type = 'text/javascript';
			fsScript.src = '/a/assets/freshservice.js';

			document.body.appendChild(fsScript);
		}
	}
}());

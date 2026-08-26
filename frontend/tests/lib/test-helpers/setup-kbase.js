import { set } from '@ember/object';

const setupKbase = function(fetchMeta, fetchLink) {

	let Kbase = {
		fetchMeta: function() { return fetchMeta.call(this, ...arguments); },
		fetchLink: function() { return fetchLink.call(this, ...arguments); }
	};
	set(window, 'Kbase', Kbase);

	let Support = {
		email: () => 'support@example.com',
		url: () => 'https://support.example.com'
	};
	set(window, 'Support', Support);
};

export { setupKbase };
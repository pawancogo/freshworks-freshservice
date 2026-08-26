export default async function () {
	const base64 = import('crypto-js/enc-base64');
	const utf8 = import('crypto-js/enc-utf8');

	return Promise.all([base64, utf8]).then(([base64, utf8]) => {
		return { base64, utf8 };
	});
}

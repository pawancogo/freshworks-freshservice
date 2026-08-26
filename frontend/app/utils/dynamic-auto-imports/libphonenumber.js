export default async function () {
  const defaultImport = import('libphonenumber-js');
	return await Promise.resolve(defaultImport);
}

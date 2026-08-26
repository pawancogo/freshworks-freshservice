
/**
 * Resolves host URLs for specified keys in the provided data object.
 *
 * @param {Object} [data={}] - The input data object containing keys to resolve.
 * @param {string[]} [keysToResolve=[]] - An array of keys whose values need to be resolved with the host.
 * @param {Object} fetchService - An object containing the host property to prepend to the values.
 * @param {string} fetchService.host - The base host URL to prepend to the values of the specified keys.
 * @returns {Object} A new object with the specified keys' values resolved to include the host.
 */
function resolveHostForLinks(data = {}, keysToResolve = [], fetchService) {
    const resolvedData = { ...data };
    keysToResolve.forEach((resolveKey) => {
        if (data[resolveKey]) {
            resolvedData[resolveKey] = fetchService.host + data[resolveKey];
        }
    });
    return resolvedData;
}

export default resolveHostForLinks;
/**
 *
 * @param {string} domain
 * @returns {string}
 * @example localhost.freshservice.com -> status.freshservice.com
 *
 */
const getStatusPageDomainSuffix = (domain) => {
  const suffix = domain?.split('.')?.slice(-2)?.join('.');
  return `status.${suffix}`;
}

/**
 *
 * @param {string} fullDomain
 * @returns {string}
 * @example localhost.freshservice.com -> localhost
 */
const getDomainName = (fullDomain) => {
  return fullDomain?.split('.')[0];
}

export {
  getDomainName,
  getStatusPageDomainSuffix
}

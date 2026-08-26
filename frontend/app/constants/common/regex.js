/**
 * Regular expression to validate email domains.
 * Supports standard domains (example.com) and wildcard subdomains (*.example.com).
 * Ensures valid domain structure with allowed characters, proper labels, and a required TLD.
 */
const WILDCARD_EMAIL_DOMAIN_REGEX = /^(\*\.)?[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$/i;

export { WILDCARD_EMAIL_DOMAIN_REGEX };

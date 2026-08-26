/**
 * Normalize allowed file extensions for portal attachment UIs (dynamic form builder + attachmentUpload).
 * Trims, strips a leading dot, lowercases, and adds jpg when jpeg is listed (native picker / validation parity with agent formserv).
 *
 * @param {Array} formats - raw extension strings from config (may include leading dots)
 * @returns {Array} normalized non-empty extensions, or [] if not a non-empty array
 */
function normalizeAcceptedAttachmentFormats(formats) {
  if (!Array.isArray(formats) || !formats.length) {
    return [];
  }
  var normalized = formats.map(function (f) {
    return String(f).trim().replace(/^\./, '').toLowerCase();
  });
  if (normalized.indexOf('jpeg') !== -1 && normalized.indexOf('jpg') === -1) {
    normalized.push('jpg');
  }
  return normalized;
}

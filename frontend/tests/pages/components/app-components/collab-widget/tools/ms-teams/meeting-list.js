import { create, attribute, triggerable } from 'ember-cli-page-object';

const copyClipboard = '.collab-controls-btn.btn-link-copy';

export default create({
	copyClipboard,
	tooltipContent: attribute('aria-label', copyClipboard),
	copyIconMouseLeave: triggerable('mouseleave', copyClipboard),
})

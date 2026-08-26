import { collection, create, isVisible } from "ember-cli-page-object";
import { find } from "@ember/test-helpers";

export default create({
	scope: '[data-test-id="description-text"]',
	descriptionRichBodyVisible: isVisible('[data-test-id="description-rich-body"]'),
	getDescriptionText: () => find('[data-test-id="description-rich-body"] [data-test-id="rich-text-content"]').innerHTML.trim(),
	attachedFiles: collection('.attach-file-action-button', {})
});

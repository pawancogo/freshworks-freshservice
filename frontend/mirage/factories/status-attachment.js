import faker from 'faker';
import attachment from "./attachment";

export default attachment.extend({
	canonical_url() {
		return faker.image.dataUri({ type: 'svg-base64' });
	}
});

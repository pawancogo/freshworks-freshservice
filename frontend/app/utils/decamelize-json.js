import { decamelize } from '@ember/string';
import { isEmpty } from '@ember/utils';

export default function decamelizeJson(json, eraseEmpty = false) {
	let deCamelizedPayload = {};

	for (var key in json) {
		if (eraseEmpty && isEmpty(json[key])) {
      deCamelizedPayload;
    } else {
      deCamelizedPayload[decamelize(key)] = json[key];
    }
	}

  return deCamelizedPayload;
}

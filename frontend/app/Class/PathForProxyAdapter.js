/**
 * @Description
 * As Per Freshworks API Guidelines, the resource paths will be in kebab case instead of underscore
 * To support the resources with the new kebab case (dasherize) guideline, this adapter should be used instead of Application Adapter
 * https://confluence.freshworks.com/pages/viewpage.action?spaceKey=PLAT&title=API+Design+Guidelines#APIDesignGuidelines-Namingofresources(%E2%80%9C-%E2%80%9Cor%E2%80%9C_%E2%80%9D-standard)

 * @Example `/api/_/my_resource` -> `/api/_/my-resource`

 * @Usage
	import { PathForProxy } from 'freshservice/Class/PathForProxyAdapter';

	export default class ItemAdapter extends PathForProxy {

	}
*/

import ApplicationAdapter from 'freshservice/adapters/application';
import { dasherize } from '@ember/string';

export default class PathForProxyAdapter extends ApplicationAdapter {

	pathForType() {
		return dasherize(super.pathForType(...arguments));
	}
}
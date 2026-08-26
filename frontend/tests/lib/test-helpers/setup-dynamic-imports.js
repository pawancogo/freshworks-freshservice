import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupFullCalendar } from 'freshservice/tests/lib/test-helpers/full-calendar';
import { setupCryptoJs } from 'freshservice/tests/lib/test-helpers/setup-cryptojs';
import { setupD3 } from 'freshservice/tests/lib/test-helpers/setup-d3';
import autoImportHighchart from 'freshservice/utils/dynamic-auto-imports/highchart';
import { setupLibPhoneNumber } from 'freshservice/tests/lib/test-helpers/setup-libphonenumber';
import { setupTributejs } from 'freshservice/tests/lib/test-helpers/setup-tribute';
import { dynamicImportMirror } from 'freshservice/utils/portal-designer';

export async function setupDynamicImports() {

	const dynamicImports = [
		setupFroalaEditor(),
		setupFullCalendar(),
		setupCryptoJs(),
		setupD3(),
		autoImportHighchart(['exporting', 'export-data', 'accessibility']),
		setupLibPhoneNumber(),
		setupTributejs(),
		dynamicImportMirror(),
		import('dhtmlx-scheduler')
	];


	return Promise.all(dynamicImports);
}

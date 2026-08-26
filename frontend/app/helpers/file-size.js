import { helper } from '@ember/component/helper';

export function fileSize(bytes) {
	if (bytes < 0) {
		bytes = 0;
	}
	if (bytes < 100) {
		return `${bytes} B`;
	} else {
		let kb = parseFloat((bytes / 1024).toFixed(2));
		let mb = parseFloat((kb / 1024).toFixed(2));
		return (kb > 1000) ? `${mb} MB` : `${kb} KB`;
	}
}

export default helper(fileSize);

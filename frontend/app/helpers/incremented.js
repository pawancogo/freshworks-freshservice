import { helper } from '@ember/component/helper';

function incremented(index) {
    index++;
    return index;
}

export default helper(incremented);

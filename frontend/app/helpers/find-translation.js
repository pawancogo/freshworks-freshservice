import { helper } from '@ember/component/helper';

function findValueFromPath(path, obj){
    return path.reduce(function(prev, curr){
			if(!prev || (prev[curr] !== "" && !prev[curr])) return null;
      return prev[curr];
    },obj)
}
export function findTranslation([path, locale], {translations={}}) {
    if(!path || !locale) return null;

    let pathArr = path.split('.');
    let translatedValue = findValueFromPath(pathArr, translations[locale]);

    return translatedValue;
}

export default helper(findTranslation);

import { isArray } from '@ember/array';

export const getDataFromAlert = (data, attr, idx = 0) => {
  const objectToFetchData = isArray(data) ? data.objectAt(idx) : data;
  return objectToFetchData?.get(attr);
}
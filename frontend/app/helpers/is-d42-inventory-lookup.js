import { helper } from '@ember/component/helper';
import { ALL_D42_INVENTORY_DATA_SOURCES } from 'freshservice/constants/d42-constants';

export default helper(function isD42InventoryLookup([customField]) {
  const source = customField?.field_options?.data_source;
  return !!source && ALL_D42_INVENTORY_DATA_SOURCES.includes(source);
});



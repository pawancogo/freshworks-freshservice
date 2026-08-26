import { getStickyTopOffset } from 'freshservice/utils/common';


const getRequestDetailsHeaderOffset = () => {
  const stickyTop = getStickyTopOffset(); //header + personalisation header
  const requestSubjectOffset = document.querySelector('.journey-details-header')?.offsetHeight || 0;
  const offsetHeight = stickyTop + requestSubjectOffset;

  return offsetHeight;
}

export {
  getRequestDetailsHeaderOffset
}
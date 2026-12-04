/* OffWorkCountdown's small ABI guard. Project MIT license applies. */
#include "quirc.h"
int owc_qr_abi_version(void) { return 1; }
int owc_qr_code_size(void) { return (int)sizeof(struct quirc_code); }
int owc_qr_data_size(void) { return (int)sizeof(struct quirc_data); }

#![no_std]
#![no_main]

use core::panic::PanicInfo;

#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    loop {}
}

#[no_mangle]
pub extern "C" fn kernel_main() {
    unsafe {
        core::ptr::write_volatile(0x3f8 as *mut u8, b'H');
    }
    loop {}
}

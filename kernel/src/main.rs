#![no_std]
#![no_main]

use core::panic::PanicInfo;

// Limine Boot Protocol requests (placed in .limine_requests section)
// The bootloader looks for this section and reads the requests
#[used]
#[link_section = ".limine_requests"]
pub static BOOTLOADER_INFO_REQUEST: [u8; 32] = [
    0xb1, 0x1a, 0xf5, 0x55, 0x08, 0x38, 0xd8, 0x83,  // ID part 1
    0xa2, 0x46, 0x5f, 0x1b, 0x2a, 0x5f, 0xa2, 0xa2,  // ID part 2
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,  // ID part 3 & 4
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,  // Revision & response
];

#[used]
#[link_section = ".limine_requests_end"]
pub static REQUESTS_END: u8 = 0;

#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    loop {}
}

#[no_mangle]
pub extern "C" fn _start() -> ! {
    serial_println!("rust-os-2: hello");
    kernel_main();
    loop {}
}

// Serial I/O at COM1 (0x3F8)
const COM1: u16 = 0x3f8;
const COM1_DATA: u16 = COM1;
const COM1_LSR: u16 = COM1 + 5;
const LSR_READY: u8 = 0x20;

#[inline]
unsafe fn serial_write_char(ch: u8) {
    // Wait for transmitter ready
    while (core::ptr::read_volatile((COM1_LSR) as *const u8) & LSR_READY) == 0 {
        core::hint::spin_loop();
    }
    core::ptr::write_volatile(COM1_DATA as *mut u8, ch);
}

#[macro_export]
macro_rules! serial_println {
    ($($arg:tt)*) => {{
        use core::fmt::Write;
        let _ = write!($crate::SerialWriter, "{}\n", format_args!($($arg)*));
    }};
}

pub struct SerialWriter;

impl core::fmt::Write for SerialWriter {
    fn write_str(&mut self, s: &str) -> core::fmt::Result {
        for ch in s.bytes() {
            unsafe {
                serial_write_char(ch);
            }
        }
        Ok(())
    }
}

pub extern "C" fn kernel_main() {
    serial_println!("kernel_main reached");
    loop {}
}

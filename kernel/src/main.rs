#![no_std]
#![no_main]

use core::panic::PanicInfo;

// Limine Boot Protocol bootloader info request
// The bootloader scans for this structure in the executable's requests section
#[repr(C)]
struct LimineBootInfoRequest {
    id: [u64; 4],       // Request ID UUID (Limine bootloader info ID)
    revision: u64,      // Revision
    response: u64,      // Response pointer (NULL from kernel, filled by bootloader)
}

// Limine bootloader info request ID (UUID)
const BOOTLOADER_INFO_ID_0: u64 = 0xf55038d8355af11a;
const BOOTLOADER_INFO_ID_1: u64 = 0xa2a25f2a1b5f46a2;
const BOOTLOADER_INFO_ID_2: u64 = 0x0000000000000000;
const BOOTLOADER_INFO_ID_3: u64 = 0x0000000000000000;

#[used]
#[link_section = ".limine_requests"]
pub static BOOTLOADER_INFO_REQUEST: LimineBootInfoRequest = LimineBootInfoRequest {
    id: [BOOTLOADER_INFO_ID_0, BOOTLOADER_INFO_ID_1, BOOTLOADER_INFO_ID_2, BOOTLOADER_INFO_ID_3],
    revision: 0,
    response: 0,
};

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

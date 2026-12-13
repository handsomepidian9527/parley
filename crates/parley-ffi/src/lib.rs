use std::ffi::{c_char, CStr, CString};

/// # Safety
/// Input must be null or a valid NUL-terminated buffer for this call.
#[no_mangle]
pub unsafe extern "C" fn parley_invoke(input: *const c_char) -> *mut c_char {
    let reply = std::panic::catch_unwind(|| {
        if input.is_null() {
            return Err("invalid_input");
        }
        let request = unsafe { CStr::from_ptr(input) }.to_str().map_err(|_| "invalid_input")?;
        parley_core::invoke(&parley_wire::parse(request)?)
    })
    .unwrap_or(Err("invalid_input"))
    .unwrap_or_else(|e| parley_wire::json!({"error":e}));
    CString::new(reply.to_string()).unwrap_or_default().into_raw()
}

/// # Safety
/// Accepts null or an outstanding allocation from parley_invoke.
#[no_mangle]
pub unsafe extern "C" fn parley_free_string(result: *mut c_char) {
    if !result.is_null() {
        drop(unsafe { CString::from_raw(result) });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn invalid_memory_inputs() {
        for input in [std::ptr::null(), c"\xff".as_ptr()] {
            unsafe {
                let result = parley_invoke(input);
                assert!(!result.is_null());
                assert_eq!(CStr::from_ptr(result).to_bytes(), br#"{"error":"invalid_input"}"#);
                parley_free_string(result);
            }
        }
    }

    #[test]
    fn round_trip() {
        for (input, output) in [
            (c"{\"op\":\"ping\"}", r#"{"ok":"pong"}"#),
            (c"{\"op\":\"version\"}", r#"{"version":"0.1.0"}"#),
            (c"bad", r#"{"error":"invalid_input"}"#),
        ] {
            unsafe {
                let ptr = parley_invoke(input.as_ptr());
                assert!(!ptr.is_null());
                assert_eq!(CStr::from_ptr(ptr).to_bytes(), output.as_bytes());
                parley_free_string(ptr);
                parley_free_string(std::ptr::null_mut());
            }
        }
    }
}

use std::ffi::{CStr, c_char};
use oxigraph::store::Store;
use oxigraph::model::{NamedNode, Quad, GraphName, Literal, NamedOrBlankNode, Term};

#[unsafe(no_mangle)]
pub extern "C" fn oxigraph_store_new() -> *mut Store {
    if let Ok(store) = Store::new() {
        Box::into_raw(Box::new(store))
    } else {
        std::ptr::null_mut()
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_free(store: *mut Store) {
    if !store.is_null() {
        unsafe {
            drop(Box::from_raw(store));
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_insert(
    store: *mut Store,
    s_uri: *const c_char,
    p_uri: *const c_char,
    o_uri: *const c_char,
) -> i32 {
    if store.is_null() || s_uri.is_null() || p_uri.is_null() || o_uri.is_null() {
        return -4;
    }
    let store = unsafe { &*store };
    
    let s_str = match unsafe { CStr::from_ptr(s_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -5,
    };
    let p_str = match unsafe { CStr::from_ptr(p_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -6,
    };
    let o_str = match unsafe { CStr::from_ptr(o_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -7,
    };

    let s = match NamedNode::new(s_str) {
        Ok(n) => NamedOrBlankNode::NamedNode(n),
        Err(_) => return -1,
    };
    let p = match NamedNode::new(p_str) {
        Ok(n) => n,
        Err(_) => return -2,
    };
    let o = match NamedNode::new(o_str) {
        Ok(n) => Term::NamedNode(n),
        Err(_) => Term::Literal(Literal::new_simple_literal(o_str)),
    };

    let quad = Quad::new(s, p, o, GraphName::DefaultGraph);
    if store.insert(quad).is_ok() {
        0
    } else {
        -3
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_contains(
    store: *mut Store,
    s_uri: *const c_char,
    p_uri: *const c_char,
    o_uri: *const c_char,
) -> i32 {
    if store.is_null() || s_uri.is_null() || p_uri.is_null() || o_uri.is_null() {
        return 0;
    }
    let store = unsafe { &*store };

    let s_str = match unsafe { CStr::from_ptr(s_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return 0,
    };
    let p_str = match unsafe { CStr::from_ptr(p_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return 0,
    };
    let o_str = match unsafe { CStr::from_ptr(o_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return 0,
    };

    let s = match NamedNode::new(s_str) {
        Ok(n) => Some(NamedOrBlankNode::NamedNode(n)),
        Err(_) => return 0,
    };
    let p = match NamedNode::new(p_str) {
        Ok(n) => Some(n),
        Err(_) => return 0,
    };
    let o = match NamedNode::new(o_str) {
        Ok(n) => Some(Term::NamedNode(n)),
        Err(_) => Some(Term::Literal(Literal::new_simple_literal(o_str))),
    };

    let has_match = store
        .quads_for_pattern(
            s.as_ref().map(|x| x.into()),
            p.as_ref().map(|x| x.into()),
            o.as_ref().map(|x| x.into()),
            None,
        )
        .next()
        .is_some();

    if has_match {
        1
    } else {
        0
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_len(store: *mut Store) -> u64 {
    if store.is_null() {
        return 0;
    }
    let store = unsafe { &*store };
    store.len().unwrap_or(0) as u64
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_remove(
    store: *mut Store,
    s_uri: *const c_char,
    p_uri: *const c_char,
    o_uri: *const c_char,
) -> i32 {
    if store.is_null() || s_uri.is_null() || p_uri.is_null() || o_uri.is_null() {
        return -4;
    }
    let store = unsafe { &*store };
    
    let s_str = match unsafe { CStr::from_ptr(s_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -5,
    };
    let p_str = match unsafe { CStr::from_ptr(p_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -6,
    };
    let o_str = match unsafe { CStr::from_ptr(o_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return -7,
    };

    let s = match NamedNode::new(s_str) {
        Ok(n) => NamedOrBlankNode::NamedNode(n),
        Err(_) => return -1,
    };
    let p = match NamedNode::new(p_str) {
        Ok(n) => n,
        Err(_) => return -2,
    };
    let o = match NamedNode::new(o_str) {
        Ok(n) => Term::NamedNode(n),
        Err(_) => Term::Literal(Literal::new_simple_literal(o_str)),
    };

    let quad = Quad::new(s, p, o, GraphName::DefaultGraph);
    if store.remove(&quad).is_ok() {
        0
    } else {
        -3
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_open(path: *const c_char) -> *mut Store {
    if path.is_null() {
        return std::ptr::null_mut();
    }
    let path_str = match unsafe { CStr::from_ptr(path) }.to_str() {
        Ok(s) => s,
        Err(_) => return std::ptr::null_mut(),
    };
    if let Ok(store) = Store::open(path_str) {
        Box::into_raw(Box::new(store))
    } else {
        std::ptr::null_mut()
    }
}

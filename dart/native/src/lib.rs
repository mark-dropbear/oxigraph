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

    let s = match NamedNode::new(s_str.to_string()) {
        Ok(n) => NamedOrBlankNode::NamedNode(n),
        Err(_) => return -1,
    };
    let p = match NamedNode::new(p_str.to_string()) {
        Ok(n) => n,
        Err(_) => return -2,
    };
    let o = match NamedNode::new(o_str.to_string()) {
        Ok(n) => Term::NamedNode(n),
        Err(_) => Term::Literal(Literal::new_simple_literal(o_str.to_string())),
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

    let s = match NamedNode::new(s_str.to_string()) {
        Ok(n) => Some(NamedOrBlankNode::NamedNode(n)),
        Err(_) => return 0,
    };
    let p = match NamedNode::new(p_str.to_string()) {
        Ok(n) => Some(n),
        Err(_) => return 0,
    };
    let o = match NamedNode::new(o_str.to_string()) {
        Ok(n) => Some(Term::NamedNode(n)),
        Err(_) => Some(Term::Literal(Literal::new_simple_literal(o_str.to_string()))),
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

    let s = match NamedNode::new(s_str.to_string()) {
        Ok(n) => NamedOrBlankNode::NamedNode(n),
        Err(_) => return -1,
    };
    let p = match NamedNode::new(p_str.to_string()) {
        Ok(n) => n,
        Err(_) => return -2,
    };
    let o = match NamedNode::new(o_str.to_string()) {
        Ok(n) => Term::NamedNode(n),
        Err(_) => Term::Literal(Literal::new_simple_literal(o_str.to_string())),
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

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_open_read_only(path: *const c_char) -> *mut Store {
    if path.is_null() {
        return std::ptr::null_mut();
    }
    let path_str = match unsafe { CStr::from_ptr(path) }.to_str() {
        Ok(s) => s,
        Err(_) => return std::ptr::null_mut(),
    };
    if let Ok(store) = Store::open_read_only(path_str) {
        Box::into_raw(Box::new(store))
    } else {
        std::ptr::null_mut()
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_query(
    store: *mut Store,
    query_uri: *const c_char,
) -> *mut c_char {
    if store.is_null() || query_uri.is_null() {
        return std::ptr::null_mut();
    }
    let store = unsafe { &*store };
    let query_str = match unsafe { CStr::from_ptr(query_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return std::ptr::null_mut(),
    };

    let evaluator = oxigraph::sparql::SparqlEvaluator::new();
    let query = match evaluator.parse_query(query_str) {
        Ok(q) => q,
        Err(e) => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": format!("Syntax error: {}", e)
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };

    let results = match query.on_store(store).execute() {
        Ok(r) => r,
        Err(e) => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": format!("Evaluation error: {}", e)
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };

    let payload = match results {
        oxigraph::sparql::QueryResults::Boolean(b) => {
            let mut buf = Vec::new();
            if oxigraph::sparql::results::QueryResultsSerializer::from_format(
                oxigraph::sparql::results::QueryResultsFormat::Json,
            )
            .serialize_boolean_to_writer(&mut buf, b)
            .is_ok()
            {
                serde_json::json!({
                    "type": "boolean",
                    "result": String::from_utf8_lossy(&buf)
                })
            } else {
                serde_json::json!({
                    "type": "error",
                    "message": "Failed to serialize boolean result"
                })
            }
        }
        oxigraph::sparql::QueryResults::Solutions(solutions) => {
            let mut buf = Vec::new();
            let vars = solutions.variables().to_vec();
            let mut serializer = match oxigraph::sparql::results::QueryResultsSerializer::from_format(
                oxigraph::sparql::results::QueryResultsFormat::Json,
            )
            .serialize_solutions_to_writer(&mut buf, vars)
            {
                Ok(s) => s,
                Err(_) => {
                    return std::ffi::CString::new(
                        serde_json::json!({
                            "type": "error",
                            "message": "Failed to initialize serializer"
                        })
                        .to_string(),
                    )
                    .unwrap()
                    .into_raw();
                }
            };
            let mut err = false;
            for solution in solutions {
                if let Ok(sol) = solution {
                    if serializer.serialize(&sol).is_err() {
                        err = true;
                        break;
                    }
                } else {
                    err = true;
                    break;
                }
            }
            if !err && serializer.finish().is_ok() {
                serde_json::json!({
                    "type": "solutions",
                    "result": String::from_utf8_lossy(&buf)
                })
            } else {
                serde_json::json!({
                    "type": "error",
                    "message": "Failed to serialize solutions"
                })
            }
        }
        oxigraph::sparql::QueryResults::Graph(triples) => {
            let mut buf = Vec::new();
            let mut serializer = oxigraph::io::RdfSerializer::from_format(oxigraph::io::RdfFormat::NTriples)
                .for_writer(&mut buf);
            let mut err = false;
            for triple in triples {
                if let Ok(t) = triple {
                    if serializer.serialize_triple(&t).is_err() {
                        err = true;
                        break;
                    }
                } else {
                    err = true;
                    break;
                }
            }
            if !err && serializer.finish().is_ok() {
                serde_json::json!({
                    "type": "graph",
                    "result": String::from_utf8_lossy(&buf)
                })
            } else {
                serde_json::json!({
                    "type": "error",
                    "message": "Failed to serialize graph"
                })
            }
        }
    };

    std::ffi::CString::new(payload.to_string()).unwrap().into_raw()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_update(
    store: *mut Store,
    update_uri: *const c_char,
) -> *mut c_char {
    if store.is_null() || update_uri.is_null() {
        return std::ptr::null_mut();
    }
    let store = unsafe { &*store };
    let update_str = match unsafe { CStr::from_ptr(update_uri) }.to_str() {
        Ok(s) => s,
        Err(_) => return std::ptr::null_mut(),
    };

    let evaluator = oxigraph::sparql::SparqlEvaluator::new();
    let prepared = match evaluator.parse_update(update_str) {
        Ok(u) => u,
        Err(e) => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": format!("Syntax error: {}", e)
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };

    let payload = match prepared.on_store(store).execute() {
        Ok(_) => serde_json::json!({
            "type": "success"
        }),
        Err(e) => serde_json::json!({
            "type": "error",
            "message": format!("Evaluation error: {}", e)
        }),
    };

    std::ffi::CString::new(payload.to_string()).unwrap().into_raw()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(std::ffi::CString::from_raw(ptr));
        }
    }
}

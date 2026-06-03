#![allow(clippy::missing_safety_doc, clippy::collapsible_if)]

use std::ffi::{CStr, c_char};
use oxigraph::store::Store;
use oxigraph::model::{NamedNode, Quad, GraphName, Literal, NamedOrBlankNode, Term};

/// Allocates and returns a new in-memory `Store` instance.
///
/// Returns a raw pointer to the allocated `Store`. If store creation fails or panics,
/// returns a null pointer.
///
/// The caller is responsible for freeing the memory of the returned store
/// by calling `oxigraph_store_free`.
#[unsafe(no_mangle)]
pub extern "C" fn oxigraph_store_new() -> *mut Store {
    std::panic::catch_unwind(|| {
        if let Ok(store) = Store::new() {
            Box::into_raw(Box::new(store))
        } else {
            std::ptr::null_mut()
        }
    }).unwrap_or(std::ptr::null_mut())
}

/// Frees the memory of the given `Store` instance.
///
/// # Safety
/// The pointer `store` must be a valid pointer to a `Store` allocated via
/// `oxigraph_store_new` or similar store creators.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_free(store: *mut Store) {
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if !store.is_null() {
            unsafe {
                drop(Box::from_raw(store));
            }
        }
    }));
}

/// Parses a raw C-string subject value to an RDF `NamedOrBlankNode`.
///
/// `s_type` determines the node type:
/// - `1` for a `NamedNode` (URI)
/// - `2` for a `BlankNode`
///
/// # Safety
/// `s_val` must be a valid null-terminated string or a null pointer.
unsafe fn build_subject(s_type: i32, s_val: *const c_char) -> Result<NamedOrBlankNode, String> {
    if s_val.is_null() {
        return Err("Subject value is null".to_string());
    }
    let s_str = unsafe { CStr::from_ptr(s_val) }
        .to_str()
        .map_err(|e| e.to_string())?
        .to_string();
    match s_type {
        1 => NamedNode::new(s_str)
            .map(NamedOrBlankNode::NamedNode)
            .map_err(|e| e.to_string()),
        2 => oxigraph::model::BlankNode::new(s_str)
            .map(NamedOrBlankNode::BlankNode)
            .map_err(|e| e.to_string()),
        _ => Err(format!("Unsupported subject type: {}", s_type)),
    }
}

/// Parses a raw C-string predicate value to an RDF `NamedNode`.
///
/// # Safety
/// `p_val` must be a valid null-terminated string or a null pointer.
unsafe fn build_predicate(p_val: *const c_char) -> Result<NamedNode, String> {
    if p_val.is_null() {
        return Err("Predicate value is null".to_string());
    }
    let p_str = unsafe { CStr::from_ptr(p_val) }
        .to_str()
        .map_err(|e| e.to_string())?
        .to_string();
    NamedNode::new(p_str).map_err(|e| e.to_string())
}

/// Parses raw FFI parameters to an RDF `Term` object representing the object position.
///
/// `o_type` determines the object type:
/// - `1` for a `NamedNode`
/// - `2` for a `BlankNode`
/// - `3` for a `Literal`
/// - `4` for a nested `Triple` (RDF-star)
///
/// `o_lang` and `o_datatype` provide language tag and datatype URI details for literal nodes.
///
/// # Safety
/// Pointer arguments must be valid null-terminated strings or null pointers.
unsafe fn build_object(
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
) -> Result<Term, String> {
    if o_val.is_null() {
        return Err("Object value is null".to_string());
    }
    let o_str = unsafe { CStr::from_ptr(o_val) }
        .to_str()
        .map_err(|e| e.to_string())?
        .to_string();
    match o_type {
        1 => NamedNode::new(o_str)
            .map(Term::NamedNode)
            .map_err(|e| e.to_string()),
        2 => oxigraph::model::BlankNode::new(o_str)
            .map(Term::BlankNode)
            .map_err(|e| e.to_string()),
        3 => {
            if !o_lang.is_null() {
                let lang_str = unsafe { CStr::from_ptr(o_lang) }
                    .to_str()
                    .map_err(|e| e.to_string())?
                    .to_string();
                if !lang_str.is_empty() {
                    return Literal::new_language_tagged_literal(o_str, lang_str)
                        .map(Term::Literal)
                        .map_err(|e| e.to_string());
                }
            }
            if !o_datatype.is_null() {
                let dt_str = unsafe { CStr::from_ptr(o_datatype) }
                    .to_str()
                    .map_err(|e| e.to_string())?
                    .to_string();
                if !dt_str.is_empty() {
                    let dt_node = NamedNode::new(dt_str).map_err(|e| e.to_string())?;
                    return Ok(Term::Literal(Literal::new_typed_literal(o_str, dt_node)));
                }
            }
            Ok(Term::Literal(Literal::new_simple_literal(o_str)))
        }
        4 => {
            let term: Term = <Term as std::str::FromStr>::from_str(&o_str).map_err(|e| e.to_string())?;
            if let Term::Triple(_) = term {
                Ok(term)
            } else {
                Err("Expected a triple term".to_string())
            }
        }
        _ => Err(format!("Unsupported object type: {}", o_type)),
    }
}

/// Parses raw FFI parameters to an RDF `GraphName`.
///
/// `g_type` determines the graph name type:
/// - `0` for the Default Graph
/// - `1` for a Named Graph (URI)
///
/// # Safety
/// `g_val` must be a valid null-terminated string or a null pointer.
unsafe fn build_graph_name(g_type: i32, g_val: *const c_char) -> Result<GraphName, String> {
    match g_type {
        0 => Ok(GraphName::DefaultGraph),
        1 => {
            if g_val.is_null() {
                return Err("Graph name value is null".to_string());
            }
            let g_str = unsafe { CStr::from_ptr(g_val) }
                .to_str()
                .map_err(|e| e.to_string())?
                .to_string();
            NamedNode::new(g_str)
                .map(GraphName::NamedNode)
                .map_err(|e| e.to_string())
        }
        _ => Err(format!("Unsupported graph name type: {}", g_type)),
    }
}

/// Helper function to build a concrete RDF `Quad` from raw FFI arguments.
///
/// # Safety
/// Pointer arguments must be valid null-terminated UTF-8 strings or null pointers.
unsafe fn build_quad(
    s_type: i32,
    s_val: *const c_char,
    p_val: *const c_char,
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
    g_type: i32,
    g_val: *const c_char,
) -> Result<Quad, i32> {
    let s = unsafe { build_subject(s_type, s_val) }.map_err(|_| -1)?;
    let p = unsafe { build_predicate(p_val) }.map_err(|_| -2)?;
    let o = unsafe { build_object(o_type, o_val, o_lang, o_datatype) }.map_err(|_| -3)?;
    let g = unsafe { build_graph_name(g_type, g_val) }.map_err(|_| -5)?;
    Ok(Quad::new(s, p, o, g))
}

/// Converts a Rust `String` into a raw `*mut c_char` pointer.
///
/// This transfers ownership of the string to the caller. The caller (Dart) is
/// responsible for freeing this memory by calling `oxigraph_free_string`.
///
/// If the input string contains an internal null byte, this function fails safely
/// by returning a fallback JSON error string instead of panicking.
fn to_c_string(s: String) -> *mut c_char {
    match std::ffi::CString::new(s) {
        Ok(c_str) => c_str.into_raw(),
        Err(_) => {
            let fallback = serde_json::json!({
                "type": "error",
                "message": "Internal error: FFI result string contained a null byte"
            });
            std::ffi::CString::new(fallback.to_string())
                .unwrap_or_else(|_| {
                    std::ffi::CString::new("{\"type\":\"error\",\"message\":\"fatal string conversion error\"}").unwrap()
                })
                .into_raw()
        }
    }
}

/// Wraps a Rust `Result` of a JSON value or error message into a raw FFI string.
///
/// This helper formats `Err` values as standard JSON error responses and converts
/// the final JSON string into a raw C-string pointer.
fn handle_result(res: Result<serde_json::Value, String>) -> *mut c_char {
    let json_val = match res {
        Ok(val) => val,
        Err(err_msg) => serde_json::json!({
            "type": "error",
            "message": err_msg
        }),
    };
    to_c_string(json_val.to_string())
}

/// Inserts a quad into the store.
///
/// Returns:
/// - `0` on success
/// - `-1` if the subject is invalid/null
/// - `-2` if the predicate is invalid/null
/// - `-3` if the object is invalid/null
/// - `-4` if the store pointer is null
/// - `-5` if the graph name is invalid
/// - `-6` if the store insert operation fails
/// - `-7` if a panic is caught during execution
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// All `*const c_char` pointers must be valid, null-terminated UTF-8 strings.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_insert(
    store: *mut Store,
    s_type: i32,
    s_val: *const c_char,
    p_val: *const c_char,
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
    g_type: i32,
    g_val: *const c_char,
) -> i32 {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() {
            return -4;
        }
        let store = unsafe { &*store };

        let quad = match unsafe { build_quad(s_type, s_val, p_val, o_type, o_val, o_lang, o_datatype, g_type, g_val) } {
            Ok(q) => q,
            Err(code) => return code,
        };

        if store.insert(quad).is_ok() {
            0
        } else {
            -6
        }
    }));
    result.unwrap_or(-7)
}

/// Checks whether the store contains a matching pattern of subject/predicate/object/graph.
///
/// Returns:
/// - `1` if a matching quad exists
/// - `0` if no matching quad exists, parameters are invalid, or pointer is null
///
/// # Safety
/// The `store` pointer must be a valid pointer to a `Store`.
/// Other pointer parameters must be valid, null-terminated UTF-8 strings or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_contains(
    store: *mut Store,
    s_type: i32,
    s_val: *const c_char,
    p_val: *const c_char,
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
    g_type: i32,
    g_val: *const c_char,
) -> i32 {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() {
            return 0;
        }
        let store = unsafe { &*store };

        let s = unsafe { build_subject(s_type, s_val) }.ok();
        let p = unsafe { build_predicate(p_val) }.ok();
        let o = unsafe { build_object(o_type, o_val, o_lang, o_datatype) }.ok();
        let g = unsafe { build_graph_name(g_type, g_val) }.ok();

        let has_match = store
            .quads_for_pattern(
                s.as_ref(),
                p.as_ref(),
                o.as_ref(),
                g.as_ref(),
            )
            .next()
            .is_some();

        if has_match {
            1
        } else {
            0
        }
    }));
    result.unwrap_or(0)
}

/// Returns the number of quads currently stored in the store.
///
/// # Safety
/// The `store` pointer must be a valid pointer to a `Store`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_len(store: *mut Store) -> u64 {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() {
            return 0;
        }
        let store = unsafe { &*store };
        store.len().unwrap_or(0) as u64
    }));
    result.unwrap_or(0)
}

/// Removes a quad from the store.
///
/// Returns:
/// - `0` on success
/// - `-1` if the subject is invalid/null
/// - `-2` if the predicate is invalid/null
/// - `-3` if the object is invalid/null
/// - `-4` if the store pointer is null
/// - `-5` if the graph name is invalid
/// - `-6` if the store remove operation fails
/// - `-7` if a panic is caught during execution
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// All `*const c_char` pointers must be valid, null-terminated UTF-8 strings.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_remove(
    store: *mut Store,
    s_type: i32,
    s_val: *const c_char,
    p_val: *const c_char,
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
    g_type: i32,
    g_val: *const c_char,
) -> i32 {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() {
            return -4;
        }
        let store = unsafe { &*store };

        let quad = match unsafe { build_quad(s_type, s_val, p_val, o_type, o_val, o_lang, o_datatype, g_type, g_val) } {
            Ok(q) => q,
            Err(code) => return code,
        };

        if store.remove(&quad).is_ok() {
            0
        } else {
            -6
        }
    }));
    result.unwrap_or(-7)
}

/// Opens a store on disk at the specified file path.
///
/// Returns a raw pointer to the allocated `Store`. If opening the store fails or panics,
/// returns a null pointer.
///
/// The caller is responsible for freeing the memory of the returned store
/// by calling `oxigraph_store_free`.
///
/// # Safety
/// The `path` pointer must be a valid, null-terminated UTF-8 path string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_open(path: *const c_char) -> *mut Store {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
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
    }));
    result.unwrap_or(std::ptr::null_mut())
}

/// Opens a store on disk in read-only mode at the specified file path.
///
/// Returns a raw pointer to the allocated `Store`. If opening the store fails or panics,
/// returns a null pointer.
///
/// The caller is responsible for freeing the memory of the returned store
/// by calling `oxigraph_store_free`.
///
/// # Safety
/// The `path` pointer must be a valid, null-terminated UTF-8 path string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_open_read_only(path: *const c_char) -> *mut Store {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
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
    }));
    result.unwrap_or(std::ptr::null_mut())
}

/// Executes a SPARQL query on the store.
///
/// Returns a pointer to a JSON-serialized string representing the query results
/// (or an error response).
///
/// The caller is responsible for freeing the returned string using `oxigraph_free_string`.
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// The `query_uri` pointer must be a valid, null-terminated UTF-8 query string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_query(
    store: *mut Store,
    query_uri: *const c_char,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() || query_uri.is_null() {
            return Err("Null pointer argument passed".to_string());
        }
        let store = unsafe { &*store };
        let query_str = unsafe { CStr::from_ptr(query_uri) }
            .to_str()
            .map_err(|e| format!("Invalid UTF-8 string for query: {}", e))?;

        let evaluator = oxigraph::sparql::SparqlEvaluator::new();
        let query = evaluator.parse_query(query_str)
            .map_err(|e| format!("Syntax error: {}", e))?;

        let results = query.on_store(store).execute()
            .map_err(|e| format!("Evaluation error: {}", e))?;

        match results {
            oxigraph::sparql::QueryResults::Boolean(b) => {
                let mut buf = Vec::new();
                oxigraph::sparql::results::QueryResultsSerializer::from_format(
                    oxigraph::sparql::results::QueryResultsFormat::Json,
                )
                .serialize_boolean_to_writer(&mut buf, b)
                .map_err(|e| format!("Failed to serialize boolean result: {}", e))?;

                Ok(serde_json::json!({
                    "type": "boolean",
                    "result": String::from_utf8_lossy(&buf).into_owned()
                }))
            }
            oxigraph::sparql::QueryResults::Solutions(solutions) => {
                let mut buf = Vec::new();
                let vars = solutions.variables().to_vec();
                let mut serializer = oxigraph::sparql::results::QueryResultsSerializer::from_format(
                    oxigraph::sparql::results::QueryResultsFormat::Json,
                )
                .serialize_solutions_to_writer(&mut buf, vars)
                .map_err(|e| format!("Failed to initialize serializer: {}", e))?;

                for solution in solutions {
                    let sol = solution.map_err(|e| format!("Failed to retrieve solution: {}", e))?;
                    serializer.serialize(&sol)
                        .map_err(|e| format!("Failed to serialize solution: {}", e))?;
                }
                serializer.finish().map_err(|e| format!("Failed to finish serialization: {}", e))?;

                Ok(serde_json::json!({
                    "type": "solutions",
                    "result": String::from_utf8_lossy(&buf).into_owned()
                }))
            }
            oxigraph::sparql::QueryResults::Graph(triples) => {
                let mut buf = Vec::new();
                let mut serializer = oxigraph::io::RdfSerializer::from_format(oxigraph::io::RdfFormat::NTriples)
                    .for_writer(&mut buf);
                for triple in triples {
                    let t = triple.map_err(|e| format!("Failed to retrieve triple: {}", e))?;
                    serializer.serialize_triple(&t)
                        .map_err(|e| format!("Failed to serialize triple: {}", e))?;
                }
                serializer.finish().map_err(|e| format!("Failed to finish serialization: {}", e))?;

                Ok(serde_json::json!({
                    "type": "graph",
                    "result": String::from_utf8_lossy(&buf).into_owned()
                }))
            }
        }
    }));
    handle_result(result.unwrap_or_else(|_| Err("Rust panicked during execution".to_string())))
}

/// Executes a SPARQL update on the store.
///
/// Returns a pointer to a JSON-serialized string representing success or failure.
///
/// The caller is responsible for freeing the returned string using `oxigraph_free_string`.
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// The `update_uri` pointer must be a valid, null-terminated UTF-8 update string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_update(
    store: *mut Store,
    update_uri: *const c_char,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() || update_uri.is_null() {
            return Err("Null pointer argument passed".to_string());
        }
        let store = unsafe { &*store };
        let update_str = unsafe { CStr::from_ptr(update_uri) }
            .to_str()
            .map_err(|e| format!("Invalid UTF-8 string for update: {}", e))?;

        let evaluator = oxigraph::sparql::SparqlEvaluator::new();
        let prepared = evaluator.parse_update(update_str)
            .map_err(|e| format!("Syntax error: {}", e))?;

        prepared.on_store(store).execute()
            .map_err(|e| format!("Evaluation error: {}", e))?;

        Ok(serde_json::json!({
            "type": "success"
        }))
    }));
    handle_result(result.unwrap_or_else(|_| Err("Rust panicked during execution".to_string())))
}

/// Maps an RDF string format name to an `RdfFormat` object.
fn parse_format(format: &str) -> Option<oxigraph::io::RdfFormat> {
    match format.to_ascii_lowercase().as_str() {
        "ntriples" | "nt" => Some(oxigraph::io::RdfFormat::NTriples),
        "nquads" | "nq" => Some(oxigraph::io::RdfFormat::NQuads),
        "turtle" | "ttl" => Some(oxigraph::io::RdfFormat::Turtle),
        "trig" => Some(oxigraph::io::RdfFormat::TriG),
        "rdfxml" | "xml" | "rdf" => Some(oxigraph::io::RdfFormat::RdfXml),
        "n3" => Some(oxigraph::io::RdfFormat::N3),
        "jsonld" | "json" => Some(oxigraph::io::RdfFormat::JsonLd {
            profile: oxigraph::io::JsonLdProfileSet::default(),
        }),
        _ => None,
    }
}

/// Loads RDF data from a string slice or a file path into the store.
///
/// `is_file` determines whether `data_or_path` represents raw RDF data (`0`)
/// or a path to an RDF file (`1`).
///
/// Returns a pointer to a JSON-serialized success or error message.
/// The caller is responsible for freeing the returned string using `oxigraph_free_string`.
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// Other pointer parameters must be valid, null-terminated UTF-8 strings or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_load(
    store: *mut Store,
    data_or_path: *const c_char,
    is_file: i32,
    format_str: *const c_char,
    base_iri: *const c_char,
    graph_name: *const c_char,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() || data_or_path.is_null() || format_str.is_null() {
            return Err("Null pointer argument passed".to_string());
        }
        let store = unsafe { &*store };
        let data_or_path = unsafe { CStr::from_ptr(data_or_path) }
            .to_str()
            .map_err(|e| format!("Invalid UTF-8 string for data/path: {}", e))?;
        let format_raw = unsafe { CStr::from_ptr(format_str) }
            .to_str()
            .map_err(|e| format!("Invalid UTF-8 string for format: {}", e))?;

        let format = parse_format(format_raw)
            .ok_or_else(|| format!("Unsupported RDF format: {}", format_raw))?;

        let mut parser = oxigraph::io::RdfParser::from_format(format);

        if !base_iri.is_null() {
            if let Ok(base_str) = unsafe { CStr::from_ptr(base_iri) }.to_str() {
                if !base_str.is_empty() {
                    parser = parser.with_base_iri(base_str)
                        .map_err(|e| format!("Invalid base IRI: {}", e))?;
                }
            }
        }

        if !graph_name.is_null() {
            if let Ok(graph_str) = unsafe { CStr::from_ptr(graph_name) }.to_str() {
                if !graph_str.is_empty() {
                    if graph_str == "default" {
                        parser = parser.with_default_graph(oxigraph::model::GraphName::DefaultGraph);
                    } else {
                        let named = oxigraph::model::NamedNode::new(graph_str.to_string())
                            .map_err(|e| format!("Invalid graph name IRI: {}", e))?;
                        parser = parser.with_default_graph(named);
                    }
                }
            }
        }

        if is_file != 0 {
            let file = std::fs::File::open(data_or_path)
                .map_err(|e| format!("Failed to open file: {}", e))?;
            store.load_from_reader(parser, file)
                .map_err(|e| format!("Loader error: {}", e))?;
        } else {
            store.load_from_slice(parser, data_or_path)
                .map_err(|e| format!("Loader error: {}", e))?;
        }

        Ok(serde_json::json!({
            "type": "success"
        }))
    }));
    handle_result(result.unwrap_or_else(|_| Err("Rust panicked during execution".to_string())))
}

/// Dumps store datasets or individual graphs to a serialized RDF string.
///
/// Returns a pointer to a JSON-serialized string containing the dumped RDF data
/// under the `"result"` key on success, or an error message on failure.
///
/// The caller is responsible for freeing the returned string using `oxigraph_free_string`.
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// Other pointer parameters must be valid, null-terminated UTF-8 strings or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_dump(
    store: *mut Store,
    format_str: *const c_char,
    graph_name: *const c_char,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() || format_str.is_null() {
            return Err("Null pointer argument passed".to_string());
        }
        let store = unsafe { &*store };
        let format_raw = unsafe { CStr::from_ptr(format_str) }
            .to_str()
            .map_err(|e| format!("Invalid UTF-8 string for format: {}", e))?;
        let format = parse_format(format_raw)
            .ok_or_else(|| format!("Unsupported RDF format: {}", format_raw))?;

        let serializer = oxigraph::io::RdfSerializer::from_format(format);

        let mut buf = Vec::new();
        if !graph_name.is_null() {
            if let Ok(graph_str) = unsafe { CStr::from_ptr(graph_name) }.to_str() {
                if !graph_str.is_empty() {
                    let from_graph = if graph_str == "default" {
                        oxigraph::model::GraphName::DefaultGraph
                    } else {
                        let named = oxigraph::model::NamedNode::new(graph_str.to_string())
                            .map_err(|e| format!("Invalid graph name IRI: {}", e))?;
                        oxigraph::model::GraphName::NamedNode(named)
                    };
                    store.dump_graph_to_writer(&from_graph, serializer, &mut buf)
                        .map_err(|e| format!("Serializer error: {}", e))?;
                } else if !serializer.format().supports_datasets() {
                    store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
                        .map_err(|e| format!("Serializer error: {}", e))?;
                } else {
                    store.dump_to_writer(serializer, &mut buf)
                        .map_err(|e| format!("Serializer error: {}", e))?;
                }
            } else if !serializer.format().supports_datasets() {
                store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
                    .map_err(|e| format!("Serializer error: {}", e))?;
            } else {
                store.dump_to_writer(serializer, &mut buf)
                    .map_err(|e| format!("Serializer error: {}", e))?;
            }
        } else if !serializer.format().supports_datasets() {
            store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
                .map_err(|e| format!("Serializer error: {}", e))?;
        } else {
            store.dump_to_writer(serializer, &mut buf)
                .map_err(|e| format!("Serializer error: {}", e))?;
        }

        let result_str = String::from_utf8_lossy(&buf).into_owned();
        Ok(serde_json::json!({
            "type": "success",
            "result": result_str
        }))
    }));
    handle_result(result.unwrap_or_else(|_| Err("Rust panicked during execution".to_string())))
}

/// Helper function to convert an RDF `Term` into its corresponding JSON representation.
fn term_to_json(term: &Term) -> serde_json::Value {
    match term {
        Term::NamedNode(node) => serde_json::json!({
            "type": "uri",
            "value": node.as_str()
        }),
        Term::BlankNode(node) => serde_json::json!({
            "type": "bnode",
            "value": node.as_str()
        }),
        Term::Literal(lit) => {
            let mut val = serde_json::json!({
                "type": "literal",
                "value": lit.value()
            });
            if let Some(lang) = lit.language() {
                val["xml:lang"] = serde_json::json!(lang);
            } else {
                val["datatype"] = serde_json::json!(lit.datatype().as_str());
            }
            val
        }
        Term::Triple(triple) => serde_json::json!({
            "type": "triple",
            "value": {
                "subject": subject_to_json(&triple.subject),
                "predicate": term_to_json(&Term::NamedNode(triple.predicate.clone())),
                "object": term_to_json(&triple.object)
            }
        })
    }
}

/// Helper function to convert an RDF `NamedOrBlankNode` into its corresponding JSON representation.
fn subject_to_json(subject: &NamedOrBlankNode) -> serde_json::Value {
    match subject {
        NamedOrBlankNode::NamedNode(node) => serde_json::json!({
            "type": "uri",
            "value": node.as_str()
        }),
        NamedOrBlankNode::BlankNode(node) => serde_json::json!({
            "type": "bnode",
            "value": node.as_str()
        })
    }
}

/// Helper function to convert an RDF `GraphName` into its corresponding JSON representation.
fn graph_name_to_json(graph_name: &GraphName) -> serde_json::Value {
    match graph_name {
        GraphName::DefaultGraph => serde_json::json!({
            "type": "default"
        }),
        GraphName::NamedNode(node) => serde_json::json!({
            "type": "uri",
            "value": node.as_str()
        }),
        GraphName::BlankNode(node) => serde_json::json!({
            "type": "bnode",
            "value": node.as_str()
        })
    }
}

/// Retrieves a list of quads matching the given pattern from the store.
///
/// Wildcards are represented by `null` values or appropriate type codes.
///
/// Returns a pointer to a JSON-serialized string containing the list of matching
/// quads on success, or an error response on failure.
///
/// The caller is responsible for freeing the returned string using `oxigraph_free_string`.
///
/// # Safety
/// The `store` pointer must be a valid, non-null pointer to a `Store`.
/// Other pointer parameters must be valid, null-terminated UTF-8 strings or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_quads_for_pattern(
    store: *mut Store,
    s_type: i32,
    s_val: *const c_char,
    p_val: *const c_char,
    o_type: i32,
    o_val: *const c_char,
    o_lang: *const c_char,
    o_datatype: *const c_char,
    g_type: i32,
    g_val: *const c_char,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if store.is_null() {
            return Err("Store pointer is null".to_string());
        }
        let store = unsafe { &*store };

        let s = unsafe { build_subject(s_type, s_val) }.ok();
        let p = unsafe { build_predicate(p_val) }.ok();
        let o = unsafe { build_object(o_type, o_val, o_lang, o_datatype) }.ok();
        let g = unsafe { build_graph_name(g_type, g_val) }.ok();

        let quads_iter = store.quads_for_pattern(
            s.as_ref(),
            p.as_ref(),
            o.as_ref(),
            g.as_ref(),
        );

        let mut json_quads = Vec::new();
        for quad_res in quads_iter {
            let quad = quad_res.map_err(|e| format!("Lookup error: {}", e))?;
            json_quads.push(serde_json::json!({
                "subject": subject_to_json(&quad.subject),
                "predicate": term_to_json(&Term::NamedNode(quad.predicate.clone())),
                "object": term_to_json(&quad.object),
                "graph": graph_name_to_json(&quad.graph_name)
            }));
        }

        Ok(serde_json::json!({
            "type": "success",
            "quads": json_quads
        }))
    }));
    handle_result(result.unwrap_or_else(|_| Err("Rust panicked during execution".to_string())))
}

/// Frees the memory of a string allocated by Rust FFI.
///
/// # Safety
/// The pointer `ptr` must be a valid pointer to a string allocated via Rust FFI
/// (e.g., returned by `oxigraph_store_query`, etc.) and must not have been freed before.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_free_string(ptr: *mut c_char) {
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(move || {
        if !ptr.is_null() {
            unsafe {
                drop(std::ffi::CString::from_raw(ptr));
            }
        }
    }));
}

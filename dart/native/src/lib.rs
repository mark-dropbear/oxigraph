#![allow(clippy::missing_safety_doc, clippy::collapsible_if)]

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
    if store.is_null() {
        return -4;
    }
    let store = unsafe { &*store };

    let s = match unsafe { build_subject(s_type, s_val) } {
        Ok(val) => val,
        Err(_) => return -1,
    };
    let p = match unsafe { build_predicate(p_val) } {
        Ok(val) => val,
        Err(_) => return -2,
    };
    let o = match unsafe { build_object(o_type, o_val, o_lang, o_datatype) } {
        Ok(val) => val,
        Err(_) => return -3,
    };
    let g = match unsafe { build_graph_name(g_type, g_val) } {
        Ok(val) => val,
        Err(_) => return -5,
    };

    let quad = Quad::new(s, p, o, g);
    if store.insert(quad).is_ok() {
        0
    } else {
        -6
    }
}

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
    if store.is_null() {
        return -4;
    }
    let store = unsafe { &*store };

    let s = match unsafe { build_subject(s_type, s_val) } {
        Ok(val) => val,
        Err(_) => return -1,
    };
    let p = match unsafe { build_predicate(p_val) } {
        Ok(val) => val,
        Err(_) => return -2,
    };
    let o = match unsafe { build_object(o_type, o_val, o_lang, o_datatype) } {
        Ok(val) => val,
        Err(_) => return -3,
    };
    let g = match unsafe { build_graph_name(g_type, g_val) } {
        Ok(val) => val,
        Err(_) => return -5,
    };

    let quad = Quad::new(s, p, o, g);
    if store.remove(&quad).is_ok() {
        0
    } else {
        -6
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

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_load(
    store: *mut Store,
    data_or_path: *const c_char,
    is_file: i32,
    format_str: *const c_char,
    base_iri: *const c_char,
    graph_name: *const c_char,
) -> *mut c_char {
    if store.is_null() || data_or_path.is_null() || format_str.is_null() {
        let err_json = serde_json::json!({
            "type": "error",
            "message": "Null pointer argument passed"
        });
        return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
    }
    let store = unsafe { &*store };
    let data_or_path = match unsafe { CStr::from_ptr(data_or_path) }.to_str() {
        Ok(s) => s,
        Err(_) => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": "Invalid UTF-8 string for data/path"
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };
    let format_raw = match unsafe { CStr::from_ptr(format_str) }.to_str() {
        Ok(s) => s,
        Err(_) => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": "Invalid UTF-8 string for format"
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };
    let format = match parse_format(format_raw) {
        Some(f) => f,
        None => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": format!("Unsupported RDF format: {}", format_raw)
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };

    let mut parser = oxigraph::io::RdfParser::from_format(format);

    if !base_iri.is_null() {
        if let Ok(base_str) = unsafe { CStr::from_ptr(base_iri) }.to_str() {
            if !base_str.is_empty() {
                match parser.with_base_iri(base_str) {
                    Ok(p) => parser = p,
                    Err(e) => {
                        let err_json = serde_json::json!({
                            "type": "error",
                            "message": format!("Invalid base IRI: {}", e)
                        });
                        return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
                    }
                }
            }
        }
    }

    if !graph_name.is_null() {
        if let Ok(graph_str) = unsafe { CStr::from_ptr(graph_name) }.to_str() {
            if !graph_str.is_empty() {
                if graph_str == "default" {
                    parser = parser.with_default_graph(oxigraph::model::GraphName::DefaultGraph);
                } else {
                    match oxigraph::model::NamedNode::new(graph_str.to_string()) {
                        Ok(named) => {
                            parser = parser.with_default_graph(named);
                        }
                        Err(e) => {
                            let err_json = serde_json::json!({
                                "type": "error",
                                "message": format!("Invalid graph name IRI: {}", e)
                            });
                            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
                        }
                    }
                }
            }
        }
    }

    let load_res = if is_file != 0 {
        match std::fs::File::open(data_or_path) {
            Ok(file) => store.load_from_reader(parser, file),
            Err(e) => {
                let err_json = serde_json::json!({
                    "type": "error",
                    "message": format!("Failed to open file: {}", e)
                });
                return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
            }
        }
    } else {
        store.load_from_slice(parser, data_or_path)
    };

    let payload = match load_res {
        Ok(_) => serde_json::json!({
            "type": "success"
        }),
        Err(e) => serde_json::json!({
            "type": "error",
            "message": format!("Loader error: {}", e)
        }),
    };

    std::ffi::CString::new(payload.to_string()).unwrap().into_raw()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxigraph_store_dump(
    store: *mut Store,
    format_str: *const c_char,
    graph_name: *const c_char,
) -> *mut c_char {
    if store.is_null() || format_str.is_null() {
        return std::ptr::null_mut();
    }
    let store = unsafe { &*store };
    let format_raw = match unsafe { CStr::from_ptr(format_str) }.to_str() {
        Ok(s) => s,
        Err(_) => return std::ptr::null_mut(),
    };
    let format = match parse_format(format_raw) {
        Some(f) => f,
        None => {
            let err_json = serde_json::json!({
                "type": "error",
                "message": format!("Unsupported RDF format: {}", format_raw)
            });
            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
        }
    };

    let serializer = oxigraph::io::RdfSerializer::from_format(format);

    let mut buf = Vec::new();
    let dump_res = if !graph_name.is_null() {
        if let Ok(graph_str) = unsafe { CStr::from_ptr(graph_name) }.to_str() {
            if !graph_str.is_empty() {
                let from_graph = if graph_str == "default" {
                    oxigraph::model::GraphName::DefaultGraph
                } else {
                    match oxigraph::model::NamedNode::new(graph_str.to_string()) {
                        Ok(named) => oxigraph::model::GraphName::NamedNode(named),
                        Err(e) => {
                            let err_json = serde_json::json!({
                                "type": "error",
                                "message": format!("Invalid graph name IRI: {}", e)
                            });
                            return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
                        }
                    }
                };
                store.dump_graph_to_writer(&from_graph, serializer, &mut buf)
                    .map(|_| ())
                    .map_err(|e| e.to_string())
            } else if !serializer.format().supports_datasets() {
                store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
                    .map(|_| ())
                    .map_err(|e| e.to_string())
            } else {
                store.dump_to_writer(serializer, &mut buf)
                    .map(|_| ())
                    .map_err(|e| e.to_string())
            }
        } else if !serializer.format().supports_datasets() {
            store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
                .map(|_| ())
                .map_err(|e| e.to_string())
        } else {
            store.dump_to_writer(serializer, &mut buf)
                .map(|_| ())
                .map_err(|e| e.to_string())
        }
    } else if !serializer.format().supports_datasets() {
        store.dump_graph_to_writer(&oxigraph::model::GraphName::DefaultGraph, serializer, &mut buf)
            .map(|_| ())
            .map_err(|e| e.to_string())
    } else {
        store.dump_to_writer(serializer, &mut buf)
            .map(|_| ())
            .map_err(|e| e.to_string())
    };

    let payload = match dump_res {
        Ok(_) => {
            let result_str = String::from_utf8_lossy(&buf).into_owned();
            serde_json::json!({
                "type": "success",
                "result": result_str
            })
        }
        Err(e) => serde_json::json!({
            "type": "error",
            "message": format!("Serializer error: {}", e)
        }),
    };

    std::ffi::CString::new(payload.to_string()).unwrap().into_raw()
}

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
    if store.is_null() {
        let err_json = serde_json::json!({
            "type": "error",
            "message": "Store pointer is null"
        });
        return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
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
        let quad = match quad_res {
            Ok(q) => q,
            Err(e) => {
                let err_json = serde_json::json!({
                    "type": "error",
                    "message": format!("Lookup error: {}", e)
                });
                return std::ffi::CString::new(err_json.to_string()).unwrap().into_raw();
            }
        };
        json_quads.push(serde_json::json!({
            "subject": subject_to_json(&quad.subject),
            "predicate": term_to_json(&Term::NamedNode(quad.predicate)),
            "object": term_to_json(&quad.object),
            "graph": graph_name_to_json(&quad.graph_name)
        }));
    }

    let payload = serde_json::json!({
        "type": "success",
        "quads": json_quads
    });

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

use super::*;
use axum::body::{to_bytes, Body};
use axum::http::Request;
use parley_core::{invoke, Vault};
use tower::ServiceExt;
fn gate(mode: &str) -> Shared {
    let token = "offline-secret".into();
    Arc::new(Gate { token, expiry: now() + 100, limit: 2, reserve: 1, mode: mode.into(), book: Mutex::default() })
}
async fn post_to(g: &Shared, a: &V, key: &str, token: &str, approve: bool) -> (u16, String) {
    let r = Request::post(format!("/v1/chat/{}", s(&a["payload"], "destination")))
        .header("authorization", format!("Bearer {token}"))
        .header("idempotency-key", key)
        .header("x-parley-approved", if approve { s(a, "digest") } else { "" })
        .extension("127.0.0.1:3011".parse::<SocketAddr>().unwrap())
        .body(Body::from(a.to_string()))
        .unwrap();
    let response = route(g.clone()).oneshot(r).await.unwrap();
    let (parts, body) = response.into_parts();
    (parts.status.as_u16(), String::from_utf8(to_bytes(body, 8192).await.unwrap().to_vec()).unwrap())
}
#[test]
fn two_previews() {
    tokio::runtime::Builder::new_current_thread().enable_time().build().unwrap().block_on(async {
        let g=gate("mock");
        let mut db=Vault::default();
        let decision:String="改藍色，讓色弱的讀者也能分辨選項。".chars().cycle().take(480).collect();
        for (k,kind,body) in [("D1","decision","紅色"),("B","dissent","色弱不易分辨"),("D2","decision",decision.as_str()),("H","note","隱藏案")] {
            let e=json!({"id":k,"device":"phone","project":if k=="H"{"secret"}else{"p"},"room":"r","topic":"t","at":1,"kind":kind,
                "body":body,"parent":"","refs":if k=="B"{json!(["D1"])}else{json!([])},"source":"owner","author":"owner",
                "visibility":"share","supersedes":if k=="D2"{json!(["D1"])}else{json!([])}});
            db.apply(&[seal(e)],false).unwrap();
        }
        let mut q=json!({"project":"p","room":"r","topic":"t","destination":"openai","mode":"chat","classes":KINDS,"refs":[],"question":"private-question"});
        let proof=|db:&Vault,q:&V| {
            let mut command=json!({"op":"preview","query":q,"state":db.state(),"now":now()});
            let preview=invoke(&command).unwrap();
            command["op"]=json!("approve");
            command["preview"]=preview["preview"].clone();
            assert!(invoke(&command).is_err());
            command["confirmed"]=json!(true);
            invoke(&command).unwrap()["approved"].clone()
        };
        let a=proof(&db,&q);
        assert_eq!(post_to(&g,&a,"A",&g.token,false).await.0,400);
        assert_eq!(post_to(&g,&a,"A","revoked",true).await.0,401);
        for (field,n,code) in [("question",3233,"invalid_payload"),("padding",12288,"invalid_payload"),("padding",16384,"invalid_request")] {
            let mut invalid=a["payload"].clone();
            invalid[field]=json!("x".repeat(n));
            assert!(post_to(&g,&approval(&invalid,now()+120),"L",&g.token,true).await.1.contains(code));
        }
        assert_eq!(g.book.lock().unwrap().calls,0);
        let first=post_to(&g,&a,"A",&g.token,true).await;
        assert_eq!(first.0,200);
        assert_eq!(first,post_to(&g,&a,"A",&g.token,true).await);
        let response=parse(&first.1).unwrap();
        let reply=s(&response,"answer");
        assert!((480..=530).contains(&reply.chars().count()));
        for (id,kind,body,author,src,parent) in [("Q","ask","private-question","owner","owner",""),("M1","answer",reply,"openai","model","Q")] {
            db.apply(&[seal(json!({"id":id,"device":"phone","project":"p","room":"r","topic":"t","at":2,"kind":kind,"body":body,
                "parent":parent,"refs":[],"source":src,"author":author,"visibility":"share","supersedes":[]}))],false).unwrap();
        }
        q["destination"]=json!("anthropic");
        q["question"]=json!("請挑戰這個回答，保留原先的反對理由。");
        q["refs"]=json!(["M1"]);
        let b=proof(&db,&q);
        let payload=&b["payload"];
        assert!(payload.to_string().len()>3232 && list(&payload["quotes"]).unwrap().iter().any(|r|r["body"]==reply));
        println!("Traditional Chinese challenge: {} chars, {} bytes, {} estimated tokens",reply.chars().count(),payload.to_string().len(),estimate(payload));
        assert_eq!(post_to(&g,&b,"A",&g.token,true).await.0,409);
        let second=post_to(&g,&b,"B",&g.token,true).await;
        assert_eq!(second.0,200);
        assert!(second.1.contains("改藍色")&&second.1.contains("色弱不易分辨")&&!b.to_string().contains("隱藏案"));
        assert_eq!(post_to(&g,&b,"C",&g.token,true).await.0,429);
        let book=g.book.lock().unwrap();
        assert_eq!((book.calls,book.spent),(2,2));
        assert!(book.logs.iter().all(|l|!["private-question","改藍色","offline-secret","色弱"].iter().any(|v|l.contains(v))));
        drop(book);
        let slow=gate("slow");
        for _ in 0..2 {assert!(post_to(&slow,&a,"X",&slow.token,true).await.1.contains("reconcile"));}
        assert_eq!(slow.book.lock().unwrap().calls,1);
    });
}
#[test]
fn atomic_reservations_and_limits() {
    let g = gate("mock");
    std::thread::scope(|scope| {
        for n in 0..8 {
            let shared = g.clone();
            scope.spawn(move || {
                let _ = shared.admit("127.0.0.1", &n.to_string(), "a", 120);
            });
        }
    });
    assert_eq!(g.book.lock().unwrap().spent, 2);
    for n in 8..24 {
        let _ = g.admit(&n.to_string(), "k", "a", 120);
    }
    assert_eq!(g.admit("last", "k", "a", 120), Err("rate_limit"));
    assert_eq!(g.admit("last", "k", "a", 180), Err("budget"));
}
#[test]
fn preflight() {
    let valid = |_: &str| "test-id".to_owned();
    for key in REQUIRED {
        for bad in ["", " ", "\n", "abc\rdef", "測試", "\\", "\"", "a b"] {
            assert!(!configured(true, 500_000, 1, |k| if key == k { bad.into() } else { valid(k) }));
        }
    }
    for (limit, cost) in [(100, 0), (10, 11), (600000, 500001)] {
        assert!(!configured(true, limit, cost, valid));
    }
    assert!(configured(true, 500_000, 500_000, valid) && configured(false, 1, 1, |_| panic!()));
}

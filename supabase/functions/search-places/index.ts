// Google 장소 검색 (활동지 #9)
// 여행방 멤버가 입력한 검색어로 Places API (New) Text Search를 호출해
// 장소 이름, 주소, 좌표, 분류를 돌려준다. 확정된 여행지가 있으면 검색어 앞에 붙여 그 근처를 먼저 찾는다.
// API 키는 앱에 넣지 않고 이 함수의 Secrets에만 둔다. 결과는 저장하지 않는다 (멤버가 고르면 앱이 places에 넣는다).
//
// 필요한 Secrets: GOOGLE_MAPS_API_KEY
// 대시보드에서 바로 붙여 넣어 배포할 수 있도록 파일 하나로 둔다.

import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_RESULTS = 8;
const DAILY_LIMIT_PER_ROOM = 200;
const SEARCH_URL = "https://places.googleapis.com/v1/places:searchText";
const FIELD_MASK = [
  "places.id",
  "places.displayName",
  "places.formattedAddress",
  "places.location",
  "places.primaryType",
  "places.types",
].join(",");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

// Google 장소 유형을 앱의 분류(food, cafe, sight, stay, etc)로 바꾼다.
const CATEGORY_TYPES: [string, string[]][] = [
  ["cafe", ["cafe", "coffee_shop", "bakery", "tea_house", "dessert_shop"]],
  ["food", ["restaurant", "food", "meal_takeaway", "bar", "korean_restaurant"]],
  ["stay", ["lodging", "hotel", "motel", "guest_house", "resort_hotel", "campground", "hostel"]],
  [
    "sight",
    [
      "tourist_attraction", "natural_feature", "park", "museum", "beach", "hiking_area",
      "national_park", "art_gallery", "amusement_park", "aquarium", "zoo", "historical_landmark",
      "cultural_landmark", "place_of_worship", "observation_deck", "garden",
    ],
  ],
];

function categoryFor(primaryType: string | undefined, types: string[]): string {
  const all = [primaryType, ...types].filter((t): t is string => !!t);
  for (const type of all) {
    for (const [category, list] of CATEGORY_TYPES) {
      if (list.includes(type) || (category === "food" && type.endsWith("_restaurant"))) return category;
    }
  }
  return "etc";
}

type GooglePlace = {
  id?: string;
  displayName?: { text?: string };
  formattedAddress?: string;
  location?: { latitude?: number; longitude?: number };
  primaryType?: string;
  types?: string[];
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });

  const authorization = req.headers.get("Authorization");
  if (!authorization) return reply(401, { error: "not_signed_in" });

  // 요청한 사용자의 권한으로 DB에 접근해 RLS(멤버만 접근)를 그대로 적용한다.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authorization } } },
  );
  const { data: userData } = await supabase.auth.getUser(authorization.replace(/^Bearer /, ""));
  if (!userData.user) return reply(401, { error: "not_signed_in" });

  let roomId: unknown;
  let query: unknown;
  try {
    ({ room_id: roomId, query } = await req.json());
  } catch {
    return reply(400, { error: "invalid_body" });
  }
  if (typeof roomId !== "string" || typeof query !== "string") return reply(400, { error: "invalid_body" });
  const keyword = query.trim().slice(0, 60);
  if (keyword.length < 2) return reply(400, { error: "query_too_short" });

  const { data: room } = await supabase
    .from("travel_rooms")
    .select("id, confirmed_destination_id")
    .eq("id", roomId)
    .maybeSingle();
  if (!room) return reply(403, { error: "not_room_member" });

  const apiKey = Deno.env.get("GOOGLE_MAPS_API_KEY")?.trim();
  if (!apiKey) return reply(503, { error: "search_unavailable", reason: "key_missing" });

  // 호출 횟수 제한 (무료 사용량 보호)
  const dayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  const { count, error: countError } = await supabase
    .from("ai_requests")
    .select("id", { count: "exact", head: true })
    .eq("room_id", roomId)
    .eq("kind", "place_search")
    .gte("created_at", dayAgo);
  if (countError) return reply(500, { error: "db_error" });
  if ((count ?? 0) >= DAILY_LIMIT_PER_ROOM) return reply(429, { error: "daily_limit" });

  // 확정된 여행지가 있고 검색어에 그 이름이 없으면 앞에 붙인다. ("성산일출봉" → "제주 성산일출봉")
  let textQuery = keyword;
  if (room.confirmed_destination_id) {
    const { data: destination } = await supabase
      .from("destinations")
      .select("name")
      .eq("id", room.confirmed_destination_id)
      .maybeSingle();
    const area = destination?.name?.trim();
    if (area && !keyword.includes(area)) textQuery = `${area} ${keyword}`;
  }

  await supabase.from("ai_requests").insert({ room_id: roomId, kind: "place_search" });

  let response: Response;
  try {
    response = await fetch(SEARCH_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": apiKey,
        "X-Goog-FieldMask": FIELD_MASK,
      },
      body: JSON.stringify({
        textQuery,
        languageCode: "ko",
        regionCode: "KR",
        pageSize: MAX_RESULTS,
      }),
      signal: AbortSignal.timeout(15_000),
    });
  } catch (error) {
    console.error(error);
    return reply(502, { error: "search_failed", reason: "unreachable" });
  }

  if (!response.ok) {
    // 키 제한, 결제 미설정, API 미사용 설정은 403, 잘못된 키는 400으로 온다.
    const detail = await response.text();
    console.error(response.status, detail);
    const reason = response.status === 403 || /API key/i.test(detail) ? "key_invalid" : `http_${response.status}`;
    return reply(502, { error: "search_failed", reason });
  }

  const data = await response.json() as { places?: GooglePlace[] };
  const results = (data.places ?? [])
    .filter((p) => p.id && p.displayName?.text)
    .slice(0, MAX_RESULTS)
    .map((p) => ({
      google_place_id: p.id,
      name: p.displayName!.text!.slice(0, 60),
      address: p.formattedAddress?.replace(/^대한민국\s*/, "").slice(0, 200) ?? null,
      lat: p.location?.latitude ?? null,
      lng: p.location?.longitude ?? null,
      category: categoryFor(p.primaryType, p.types ?? []),
    }));

  return reply(200, { query: textQuery, results });
});

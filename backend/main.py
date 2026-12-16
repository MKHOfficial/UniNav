from __future__ import annotations
from heapq import heappop, heappush
from typing import Any
import math
from fastapi import FastAPI, HTTPException, UploadFile, File
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from auth_api import router as auth_router
from university_api import router as university_api_router

app = FastAPI(title="UniNav API", version="0.1.0", description="D1 prototype API: indoor destinations, A* routing and initial computer vision processing.")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_credentials=False, allow_methods=["*"], allow_headers=["*"])
app.include_router(auth_router)
app.include_router(university_api_router)

# Demonstration coordinates and distances only. Replace after surveying the selected UOG building.
NODES: dict[str, dict[str, Any]] = {
    "entrance": {"label": "Main entrance", "x": 75, "y": 240},
    "junction_west": {"label": "West corridor", "x": 250, "y": 240},
    "junction_center": {"label": "Central junction", "x": 430, "y": 240},
    "junction_east": {"label": "East corridor", "x": 610, "y": 240},
    "room_205": {"label": "Room 205 access", "x": 447, "y": 330},
    "lab": {"label": "Computer laboratory access", "x": 610, "y": 150},
    "admin": {"label": "Administration office access", "x": 250, "y": 150},
    "library": {"label": "Library access", "x": 75, "y": 330},
}
EDGES: dict[str, list[tuple[str, float]]] = {
    "entrance": [("junction_west", 18), ("library", 12)],
    "junction_west": [("entrance", 18), ("junction_center", 19), ("admin", 10)],
    "junction_center": [("junction_west", 19), ("junction_east", 18), ("room_205", 9)],
    "junction_east": [("junction_center", 18), ("lab", 10)],
    "room_205": [("junction_center", 9)], "lab": [("junction_east", 10)],
    "admin": [("junction_west", 10)], "library": [("entrance", 12)],
}
DESTINATIONS = [
    {"id":"room_205","name":"Room 205","category":"Classroom","floor":2,"node_id":"room_205"},
    {"id":"lab","name":"Computer Science Lab","category":"Laboratory","floor":2,"node_id":"lab"},
    {"id":"admin","name":"Administration Office","category":"Office","floor":2,"node_id":"admin"},
    {"id":"library","name":"Central Library","category":"Facility","floor":2,"node_id":"library"},
]
START_NODES = [
    {"id":"entrance","name":"Main entrance"},
    {"id":"junction_west","name":"West corridor"},
    {"id":"junction_center","name":"Central junction"},
]
MAX_IMAGE_BYTES = 8 * 1024 * 1024

class RouteRequest(BaseModel):
    start_node: str
    destination_id: str

class RouteResponse(BaseModel):
    path: list[str]
    labels: list[str]
    distance_m: float
    estimated_minutes: int
    instructions: list[str]
    algorithm: str = "A*"

def heuristic(a: str, b: str) -> float:
    ax, ay = NODES[a]["x"], NODES[a]["y"]
    bx, by = NODES[b]["x"], NODES[b]["y"]
    # Coordinates are schematic; scale keeps heuristic conservative relative to edge weights.
    return math.hypot(ax - bx, ay - by) / 20.0

def astar(start: str, goal: str) -> tuple[list[str], float]:
    if start not in NODES or goal not in NODES:
        raise ValueError("Unknown start or destination node.")
    frontier: list[tuple[float, str]] = []
    heappush(frontier, (heuristic(start, goal), start))
    came_from: dict[str, str | None] = {start: None}
    costs: dict[str, float] = {start: 0.0}
    while frontier:
        _, current = heappop(frontier)
        if current == goal:
            break
        for neighbour, weight in EDGES.get(current, []):
            new_cost = costs[current] + weight
            if neighbour not in costs or new_cost < costs[neighbour]:
                costs[neighbour] = new_cost
                heappush(frontier, (new_cost + heuristic(neighbour, goal), neighbour))
                came_from[neighbour] = current
    if goal not in came_from:
        raise ValueError("No walkable route exists between these locations.")
    path: list[str] = []
    current: str | None = goal
    while current is not None:
        path.append(current)
        current = came_from[current]
    path.reverse()
    return path, costs[goal]

def instructions_for(path: list[str]) -> list[str]:
    if len(path) == 1:
        return ["You are already at your selected destination."]
    result = [f"Start at {NODES[path[0]]['label']}."]
    for i, node in enumerate(path[1:], start=1):
        label = NODES[node]["label"]
        result.append(f"Arrive at {label}." if i == len(path)-1 else f"Continue along the corridor towards {label}.")
    return result

@app.get("/")
def root(): return {"service":"UniNav API","status":"running","docs":"/docs"}
@app.get("/api/health")
def health(): return {"status":"ok","service":"uninav-api"}
@app.get("/api/buildings")
def buildings(): return {"buildings":[{"id":"building_a","name":"Building A","floors":[2],"is_demo_data":True}]}
@app.get("/api/start-nodes")
def start_nodes(): return {"start_nodes":START_NODES,"is_demo_data":True}
@app.get("/api/map")
def map_layout():
    nodes = [{"id": node_id, **node} for node_id, node in NODES.items()]
    edges = []
    seen_edges = set()
    for source, neighbours in EDGES.items():
        for target, distance in neighbours:
            edge_key = tuple(sorted((source, target)))
            if edge_key in seen_edges:
                continue
            seen_edges.add(edge_key)
            edges.append(
                {"from": source, "to": target, "distance_m": distance}
            )
    return {"nodes": nodes, "edges": edges, "is_demo_data": True}
@app.get("/api/destinations")
def destinations(q: str | None = None):
    items = DESTINATIONS if not q else [d for d in DESTINATIONS if q.casefold() in d["name"].casefold() or q.casefold() in d["category"].casefold()]
    return {"destinations":items,"is_demo_data":True}
@app.post("/api/route", response_model=RouteResponse)
def calculate_route(request: RouteRequest):
    destination = next((d for d in DESTINATIONS if d["id"] == request.destination_id), None)
    if destination is None: raise HTTPException(status_code=404, detail="Destination was not found.")
    try: path, distance = astar(request.start_node, destination["node_id"])
    except ValueError as exc: raise HTTPException(status_code=400, detail=str(exc)) from exc
    minutes = max(1, math.ceil(distance / 1.2 / 60))
    return RouteResponse(path=path, labels=[NODES[n]["label"] for n in path], distance_m=round(distance,1), estimated_minutes=minutes, instructions=instructions_for(path))
@app.post("/api/vision/recognize")
async def recognize_landmark(image: UploadFile = File(...)):
    """Runs initial ORB feature extraction. It is not landmark identification until reference images are configured."""
    content = await image.read(MAX_IMAGE_BYTES + 1)
    await image.close()
    if not content: raise HTTPException(status_code=400, detail="Uploaded image is empty.")
    if len(content) > MAX_IMAGE_BYTES: raise HTTPException(status_code=413, detail="Image must be smaller than 8 MB.")
    try:
        import cv2
        import numpy as np
        decoded = cv2.imdecode(np.frombuffer(content, dtype=np.uint8), cv2.IMREAD_COLOR)
        if decoded is None: raise HTTPException(status_code=400, detail="File is not a supported image.")
        height, width = decoded.shape[:2]
        gray = cv2.cvtColor(decoded, cv2.COLOR_BGR2GRAY)
        keypoints, _ = cv2.ORB_create(nfeatures=500).detectAndCompute(gray, None)
        return {"status":"image_processed","image_width":width,"image_height":height,"detected_features":len(keypoints),"recognition":"reference_database_required","message":"Image processing works. Add surveyed landmark reference images to enable matching."}
    except HTTPException: raise
    except Exception as exc: raise HTTPException(status_code=500, detail=f"Image processing failed: {exc}") from exc

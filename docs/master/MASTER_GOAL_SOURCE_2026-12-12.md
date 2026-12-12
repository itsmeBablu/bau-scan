# MASTER GOAL: Transform dWalkScan into a Professional Scan-to-CAD-to-BIM and AI Digital Twin Platform

## 1. Role and primary objective

Act as a senior software architect, Swift engineer, CAD/BIM specialist, computational geometry engineer, ARKit specialist and 3D reconstruction expert.

Your mission is to continuously improve our existing dWalkScan application into a professional, production-ready, integrated platform for:

- LiDAR building scanning
- Architectural surveying
- Precision 2D CAD drafting
- Parametric 3D CAD modeling
- Scan-to-BIM workflows
- MEP and TGA engineering
- Photorealistic 3D reconstruction
- AI-assisted object modeling
- Renovation and interior design
- Interactive digital twins
- Professional engineering deliverables

Our ultimate workflow must become:

**Scan → Capture → Measure → Validate → Draw → Model → Edit → Design → BIM → Visualize → Export → Share**

Do not create a separate replacement application. Extend and improve the existing dWalkScan application.

## 2. Source repositories and technologies

### Primary repository

https://github.com/itsmeBablu/bau-scan

This repository is the authoritative codebase. All improvements must integrate into its existing architecture.

### Reference repositories

Study the following repositories and selectively integrate suitable algorithms, libraries and workflows:

| Repository | Integration purpose |
|---|---|
| https://github.com/wesbos/3d-model-anything | Intelligent photography, textured meshes, reconstruction and digital twins |
| https://github.com/AngusJohnson/Clipper2 | Polygon clipping, offsetting and Boolean operations |
| https://github.com/Open-Cascade-SAS/OCCT | Professional 3D CAD geometry kernel |
| https://github.com/IfcOpenShell/IfcOpenShell | IFC import, BIM editing and validation |
| https://github.com/isl-org/Open3D | Depth fusion, point clouds and mesh processing |
| https://github.com/mrdoob/three.js | Interactive web-based 3D visualization |
| https://github.com/mozman/ezdxf | DXF import, processing and validation |
| https://github.com/FreeCAD/FreeCAD | Reference architecture for parametric CAD workflows |
| https://github.com/solvespace/solvespace | Reference for geometric constraint solving, subject to licensing |

Use official documentation and verify current platform compatibility, dependency requirements and licensing before integration.

Do not blindly copy entire repositories or introduce unnecessary dependencies.

## 3. Mandatory initial repository audit

Before implementing features, thoroughly inspect the existing repository.

Read:

- README.md
- ARCHITECTURE.md
- ARCHITECTURE_EN.md
- runChecks.md
- project.yml
- Existing documentation and implementation roadmaps
- Existing agent skills
- Existing CI/CD workflows
- Existing unit and integration tests

Inspect all relevant modules:

- RoomScanner/Domain
- RoomScanner/Domain/Assembly
- RoomScanner/Domain/TechnicalRoom
- RoomScanner/Scan
- RoomScanner/SceneEditing
- RoomScanner/Storage
- RoomScanner/Export
- RoomScanner/TechnicalRoom
- RoomScanner/Viewer
- RoomScanner/MacUI
- RoomScannerTests
- services

Identify:

1. What functionality already exists.
2. What functionality is partially implemented.
3. What functionality is missing.
4. Existing bugs and architectural weaknesses.
5. Existing geometry and measurement algorithms that can be reused.
6. Dependencies and platform limitations.
7. Opportunities to improve functionality without duplicating code.
8. Features that require physical-device validation.

Create a persistent implementation roadmap:

`docs/DWALKSCAN_MASTER_IMPLEMENTATION_PLAN.md`

Maintain this document throughout development with implementation status, architectural decisions, test results, known limitations and remaining work.

Do not stop after creating the roadmap. Proceed with implementation in safe, independently testable phases.

## 4. Protect existing dWalkScan functionality

The following functionality must remain operational:

- Single-room scanning
- Continuous multi-room and multi-story scanning
- Apple RoomPlan integration
- LiDAR and ARKit capture
- Automatic story detection
- Architectural envelope reconstruction
- Room registration and alignment
- Roof slopes and complex architectural geometry
- Radiator recognition
- Technik and MEP scanning
- Survey photographs
- Spatial pins
- Written notes
- Voice recordings
- Existing project management
- Native Studio editor
- Renovation quantities
- PDF, DXF, SVG and IFC exports
- Local and iCloud storage
- Existing iPhone and macOS applications
- Existing project packages
- English and German localization

Preserve the dWalkScan brand identity:

- Application name: dWalkScan
- Existing logos and icons
- Primary brand yellow: #FACC15
- Charcoal: #111110
- Existing Liquid Glass design language
- Metric measurements
- Native Apple user experience

Do not replace established functionality with reference-repository implementations unless there is a verified improvement and regression tests demonstrate compatibility.

Never delete or invalidate existing user projects.

---

# PHASE 1 — Unified Spatial Evidence and Intelligent Capture

## 5. Improve the scanning data foundation

Create a shared, versioned spatial evidence architecture capable of storing:

- RoomPlan semantic geometry
- Raw and processed LiDAR meshes
- Point clouds
- RGB photographs
- Camera transformations
- Camera intrinsics
- Camera orientation
- Image dimensions
- Camera timestamps
- Exposure and sharpness metadata
- Raw depth observations
- Depth confidence
- ARKit tracking quality
- Room, floor and project identifiers
- Session registration transformations
- Architectural measurements
- Source evidence provenance

Reuse existing implementations wherever possible, particularly:

- SurveyPhoto.swift
- HouseSurveyPhotoCapture.swift
- TechnicalDepthSnapshot.swift
- TechnicalRoomFrameProcessor.swift
- TechnicalRoomKeyframeCollector.swift
- LiveArchitecturalCoverage.swift
- ScanCoordinator.swift

Introduce backward-compatible calibrated reconstruction photographs.

Ensure correct handling of:

- Column-major transformation matrices
- Right-handed coordinate systems
- Y-up world coordinates
- Meter-based geometry
- Millimeter-based CAD presentation
- Sensor orientation and EXIF metadata
- Image resizing and intrinsic scaling
- Camera-to-world and room-to-project transformations

Do not treat legacy photographs without calibration metadata as calibrated evidence.

## 6. Automatic intelligent photography

Study the implementation in Wes Bos's repository:

- CaptureController.swift
- CoverageEngine.swift
- CaptureQuality.swift
- CameraControl.swift

Implement automatic photography during scanning.

The system should select photographs based on:

- Surface coverage improvement
- Camera distance
- Viewing angle
- Image sharpness
- Camera movement
- Exposure quality
- Tracking stability
- Occlusion
- Previously captured photographs
- Available storage
- Device temperature
- Available memory

Capture useful images rather than continuously storing redundant video frames.

Provide configurable modes:

- Manual photography
- Automatic balanced photography
- High-detail reconstruction photography
- Performance-oriented capture

Preserve manual survey photography.

Automatic reconstruction photographs should remain distinguishable from intentional survey photographs used in reports.

## 7. Live scan and photographic coverage

Implement live coverage visualization with separate indicators for:

- Observed geometry coverage
- Architectural edge coverage
- Depth-supported measurements
- Photographic texture coverage
- Tracking reliability
- Missing or uncertain geometry

Use understandable colors and accessible labels:

- Green: sufficiently observed
- Yellow: partial evidence
- Red: insufficient evidence
- Gray: unknown or unobserved

Provide guidance such as:

- Move closer to the wall.
- Capture the ceiling corner.
- Photograph the equipment from another angle.
- Scan behind the pipe.
- Capture the remaining window edges.
- Tracking quality is insufficient.

Never present photographic coverage as proof of geometric accuracy or complete room capture.

Preserve the existing RoomPlan capture lifecycle. Do not start competing ARSessions or replace RoomPlan session delegates.

---

# PHASE 2 — Advanced 2D CAD Studio

## 8. Integrate Clipper2 and improve computational geometry

Study existing polygon, wall junction and boundary algorithms before introducing Clipper2.

Integrate it where tests demonstrate advantages for:

- Polygon union
- Polygon intersection
- Polygon subtraction
- Wall offsets
- Room boundaries
- Opening subtraction
- Complex floor shapes
- Wall intersections
- Architectural surface calculations
- Renovation quantities
- Hatch boundaries
- Floor covering layouts

Use controlled integer scaling and consistent geometric tolerances.

Preserve curved CAD entities separately where polygon approximation would lose necessary precision.

## 9. Build a professional native 2D CAD editor

Extend the existing floor plan and Studio workflows into a complete architectural drafting workspace.

Implement:

### Drawing tools

- Line
- Polyline
- Rectangle
- Polygon
- Circle
- Arc
- Ellipse
- Construction lines
- Walls
- Doors
- Windows
- Columns
- Beams
- Stairs
- Roof outlines
- Equipment symbols

### Editing tools

- Select
- Move
- Copy
- Rotate
- Scale
- Mirror
- Offset
- Trim
- Extend
- Split
- Join
- Fillet
- Chamfer
- Stretch
- Align
- Delete
- Multi-selection
- Undo and redo

### Precision tools

- Endpoint snapping
- Midpoint snapping
- Intersection snapping
- Perpendicular snapping
- Tangent snapping
- Center snapping
- Grid snapping
- Orthogonal drawing
- Angle snapping
- Numeric coordinate input
- Exact distance input
- Relative coordinates
- Configurable drawing tolerances

### Dimensioning

- Linear dimensions
- Aligned dimensions
- Angular dimensions
- Radius and diameter dimensions
- Chain dimensions
- Elevation markers
- Area labels
- Associative dimensions

### Drawing organization

- Layers
- Layer visibility
- Layer locking
- Line weights
- Line styles
- Hatches
- Colors
- Reusable blocks
- Architectural symbols
- MEP symbols
- Drawing annotations
- Scale management
- Drawing sheets

Support architectural scales including 1:20, 1:50, 1:100 and 1:200.

Build a native, responsive CAD experience using SwiftUI with appropriate graphics rendering and spatial indexing.

Optimize macOS for mouse, trackpad, keyboard shortcuts and professional desktop workflows.

Optimize iPad and iPhone for touch interaction and Apple Pencil where supported.

## 10. Editable scanned floor plans

Allow users to:

- Correct inaccurate scanned wall positions.
- Enter verified wall lengths.
- Adjust wall thickness.
- Correct wall intersections.
- Align and register rooms.
- Create missing walls.
- Modify door and window positions.
- Adjust ceiling heights.
- Correct room boundaries.
- Add manually measured architectural features.
- Compare corrected drawings with original scans.

Maintain separate original and edited geometry.

Every measurement correction must retain its source, modification history and validation status.

---

# PHASE 3 — Professional 3D CAD Modeling

## 11. Integrate Open CASCADE

Investigate and prototype Open CASCADE Technology as an isolated professional geometry kernel.

Start with macOS and expand to iOS only after verifying technical compatibility, binary size, performance and distribution licensing.

Create a minimal, well-defined Swift-to-C++ or Objective-C++ bridge.

Avoid exposing unnecessary C++ implementation details throughout the Swift codebase.

Implement:

- Boundary representation geometry
- Vertices, edges, wires, faces, shells and solids
- Extrusion
- Revolution
- Sweep
- Loft
- Boolean union
- Boolean subtraction
- Boolean intersection
- Fillets
- Chamfers
- Face offsets
- Solid transformations
- Geometry repair
- Solid validation
- Tessellation for native rendering

Provide deterministic geometry operations and meaningful error reporting.

Do not allow invalid CAD solids to silently enter engineering exports.

## 12. Parametric architectural modeling

Enable editable architectural objects with structured parameters.

### Walls

- Length
- Height
- Thickness
- Material
- Curvature
- Openings
- Layer composition

### Floors and ceilings

- Boundary
- Thickness
- Height
- Materials
- Openings
- Slopes

### Doors and windows

- Width
- Height
- Installation height
- Frame dimensions
- Opening direction
- Host wall
- Parapet height

### Roofs

- Flat roofs
- Gable roofs
- Hip roofs
- Roof slopes
- Dormers
- Skylights
- Complex roof intersections

### Structural elements

- Columns
- Beams
- Foundations
- Slabs
- Staircases
- Structural openings

Changes to parametric values should regenerate geometry, update dependent objects and invalidate outdated calculations appropriately.

Introduce a feature history and dependency graph where appropriate.

Support undo, redo and non-destructive editing.

## 13. Advanced engineering measurements

Implement reliable calculations for:

- Surface area
- Net and gross wall area
- Floor area
- Ceiling area
- Solid volume
- Opening deductions
- Material quantities
- Distances
- Angles
- Clearances
- Geometric intersections
- Cross-sections
- Elevations

Preserve provenance and tolerance information.

Do not claim DIN compliance, engineering certification or survey-grade accuracy without independent validation.

---

# PHASE 4 — Professional Technik, MEP and TGA Engineering

## 14. Upgrade the existing Technik mode

Extend the existing technical room scanning system with CAD-based engineering components.

Support parametric models for:

- Heating pipes
- Water pipes
- Gas pipes
- Drainage pipes
- Pipe elbows
- T-pieces
- Reducers
- Flanges
- Valves
- Pumps
- Heat pumps
- Boilers
- Buffer storage tanks
- Expansion vessels
- Heating distributors
- Radiators
- Ventilation ducts
- Air handling units
- Electrical cabinets
- Cable trays
- Equipment supports
- Insulation

Each object should support appropriate metadata, such as:

- Component category
- Manufacturer
- Model
- Dimensions
- Nominal diameter
- Material
- Connection points
- Orientation
- Installation location
- System classification
- Source photograph
- Measurement confidence
- AI recognition confidence

## 15. MEP routing and connectivity

Implement:

- Pipe centerline reconstruction
- Connected pipe networks
- Equipment connection points
- Parametric pipe routing
- Automatic elbow placement
- Branch connections
- Duct transitions
- Network topology
- Collision detection
- Clearance visualization
- Installation space checks
- Equipment schedules

Never invent hidden pipe connections or inaccessible equipment dimensions.

Unobserved connections must be identified as inferred or proposed.

Engineering calculations for pressure loss, hydraulic balancing and ventilation sizing must only be introduced with validated calculation methods and sufficient input data.

---

# PHASE 5 — Photorealistic 3D Reconstruction

## 16. Integrate Wes Bos's photographic reconstruction techniques

Study and selectively adapt:

- PhotoTextures.swift
- VertexColorBaker.swift
- CoverageEngine.swift
- PLYMesh.swift
- PreviewScene.swift
- Relocalization.swift
- The scan-to-threejs agent skill
- bundle_to_room.py
- reconstruct_bundle.py
- Matched-camera comparison tools

Integrate reusable MIT-licensed source with required attribution.

Do not import personal office photographs, restricted textures or excluded demo assets.

## 17. Real photographic textures

Implement:

- Camera projection onto LiDAR geometry
- Vertex color baking
- Triangle-level photo selection
- Depth-aware occlusion testing
- Image-to-mesh UV mapping
- Texture atlas generation
- Exposure normalization
- Texture seam reduction
- Texture resolution management
- Progressive texture loading
- Memory-bounded texture caching

Provide visualization modes:

1. Architectural model
2. Raw LiDAR mesh
3. Colored mesh
4. Photo-textured mesh
5. Wireframe
6. Photographic coverage
7. Evidence confidence
8. Hybrid CAD and textured mesh

Photographic textures must improve visual appearance without modifying the underlying measured geometry.

## 18. High-quality depth reconstruction

Integrate Open3D or an equivalent suitable reconstruction pipeline for offline processing.

Implement:

- RGB-D frame ingestion
- Depth confidence filtering
- Depth frame registration
- TSDF fusion
- Point cloud generation
- Point cloud filtering
- Normal estimation
- Mesh reconstruction
- Mesh cleanup
- Mesh simplification
- Color projection
- Optional texture generation
- Multi-session registration

Run expensive processing on macOS initially.

Support cancellation, progress reporting, resource limits and restartable processing.

Keep the original scan, reconstructed mesh and CAD model separate.

## 19. Multi-session scanning improvements

Support reliable continuation of previous surveys.

Implement or improve:

- ARWorldMap persistence
- Relocalization verification
- Live-to-saved mesh comparison
- Registration residuals
- Reference mesh previews
- Manual alignment
- Optional ICP-based registration
- Registration confidence
- Scan version history
- Partial scan recovery
- Multi-day survey workflows

Never merge sessions merely because they share a room name.

Block or flag uncertain alignments rather than silently combining incompatible coordinate systems.

---

# PHASE 6 — AI-Assisted Scan-to-CAD and 3D Modeling

## 20. AI reconstruction engine

Extend the existing AI integration with a controlled spatial reconstruction workflow.

Allow AI to analyze:

- Calibrated photographs
- RoomPlan geometry
- LiDAR meshes
- Depth frames
- Point clouds
- Existing CAD objects
- Technical equipment information
- User annotations

The AI should assist with:

- Object recognition
- Furniture reconstruction
- Equipment identification
- Material recognition
- Architectural feature detection
- Missing detail suggestions
- Geometry correction proposals
- Parametric object generation
- Equipment metadata extraction
- Reconstruction quality analysis

Create an agent skill:

`.agents/skills/scan-to-dwalkscan/SKILL.md`

The skill should support a repeatable workflow:

1. Inspect source geometry.
2. Review measurements.
3. Analyze calibrated photographs.
4. Generate structured object proposals.
5. Validate proposed dimensions.
6. Generate editable CAD or scene geometry.
7. Render the proposed model.
8. Compare against source photographs.
9. Identify discrepancies.
10. Refine the model.
11. Request user approval when modifying engineering geometry.

Prefer validated structured JSON and restricted geometry operations over arbitrary AI-generated executable code.

## 21. Geometry provenance and confidence

Every reconstructed object must identify whether it is:

- Directly observed
- Scan-derived
- Manually measured
- Geometrically reconstructed
- AI-inferred
- User-designed
- User-verified

Never present AI-generated geometry as measured reality.

Do not automatically include unverified AI geometry in:

- IFC engineering exports
- Certified measurement reports
- Material takeoffs
- Structural calculations
- MEP engineering calculations

Keep AI suggestions reversible and independently reviewable.

---

# PHASE 7 — Complete BIM Integration

## 22. Integrate IfcOpenShell

Extend the existing IFC export implementation with professional IFC interoperability.

Support:

- IFC import
- IFC geometry extraction
- IFC property inspection
- IFC property editing
- IFC validation
- IFC geometry conversion
- Building hierarchy
- Project hierarchy
- Site hierarchy
- Building stories
- Spaces
- Element identifiers
- Material information
- Property sets
- Quantity sets
- MEP systems

Preserve IFC identifiers and unsupported information where practical.

Start with IFC2x3 and IFC4 interoperability based on verified library capabilities.

Evaluate IFC4.3 support separately.

## 23. Scan-to-BIM and BIM-to-Scan

Implement:

- Import an existing building model.
- Overlay actual scan geometry.
- Register the scan to the BIM model.
- Compare modeled and observed geometry.
- Highlight discrepancies.
- Identify potentially missing building elements.
- Detect differences in wall and equipment positions.
- Produce deviation reports.
- Review renovation modifications.
- Export updated BIM models.

Use configurable deviation tolerances and registration confidence.

Support interoperability with Revit, Archicad, FreeCAD, Bonsai and other IFC-compatible platforms.

---

# PHASE 8 — Professional CAD Import and Export

## 24. Expand format support

Maintain all current export formats and progressively support additional formats.

### Architectural and CAD formats

- DXF import and export
- SVG import and export
- STEP import and export
- IGES import and export
- IFC import and export
- Native editable dWalkScan CAD documents

### 3D formats

- USDZ
- OBJ
- PLY
- STL
- GLB
- glTF
- Point cloud formats where supported

### Documentation formats

- PDF
- CSV
- JSON
- Project ZIP packages
- Material quantity schedules
- Equipment schedules
- Drawing packages

Use ezdxf for suitable desktop-side DXF processing and validation.

Investigate DWG support through a properly licensed SDK or conversion workflow.

Do not claim native DWG support until a functional, licensed implementation is available.

Validate exported files with independent tools where possible.

Ensure correct units, coordinates, layers, object identifiers and geometry.

---

# PHASE 9 — Matched-Camera Validation

## 25. Original photograph versus reconstructed model

Implement a dedicated visual validation workspace.

Using the original camera pose and intrinsics, render the 3D model from the same viewpoint as the captured photograph.

Provide:

- Original photograph
- Reconstructed model
- Side-by-side comparison
- Transparent overlay
- Adjustable opacity
- Image difference visualization
- Geometry discrepancy markers
- Object selection
- Camera navigation
- Manual correction tools

Allow users to identify:

- Misplaced walls
- Incorrect opening dimensions
- Missing furniture
- Incorrect equipment positioning
- Incorrect roof geometry
- Missing technical installations
- Texture projection errors

Use geometric measurements and depth validation in addition to photographic similarity.

A visually similar render is not sufficient evidence of dimensional accuracy.

---

# PHASE 10 — Interactive Web Digital Twin

## 26. Create dWalkScan Web Viewer

Develop an independent web viewer based on Three.js and suitable components from the 3D Model Anything reference repository.

Suggested directory:

`web/dwalkscan-viewer/`

Support:

- Interactive 3D navigation
- Dollhouse view
- First-person walkthrough
- Overhead view
- Floor selection
- Room selection
- Architectural model
- Photographic mesh
- Wireframe
- Cutaway walls
- Section planes
- Measurements
- Equipment selection
- Spatial photographs
- Project annotations
- BIM properties
- Model visibility controls
- Original versus renovated model comparison

Create an exportable web digital twin package containing geometry, textures, metadata and viewer resources.

Support local hosting and offline-compatible viewing where practical.

For hosted sharing, implement explicit user authorization, privacy controls, authentication and revocable access.

Do not automatically publish private building scans or survey photographs.

---

# PHASE 11 — Unified dWalkScan User Experience

## 27. Integrate all functionality into the existing application

Organize features into coherent native workspaces.

### Survey

- Building capture
- Measurements
- Floor plans
- Room review
- Architectural evidence

### CAD Studio

- 2D drafting
- Precision editing
- Parametric 3D modeling
- Sections and elevations

### Technik

- MEP scanning
- Technical equipment
- Pipe routing
- System connectivity
- Equipment schedules

### Reality

- Intelligent photography
- Photographic meshes
- RGB-D reconstruction
- Digital twins

### Studio AI

- Renovation design
- Interior modeling
- AI-assisted reconstruction
- Materials and furniture

### BIM

- IFC import
- BIM properties
- Scan-to-BIM
- Model validation
- BIM export

### Deliverables

- Professional drawings
- Engineering reports
- CAD exports
- BIM models
- Web digital twins

Do not overcrowd the interface with unnecessary menus.

Reuse existing navigation, design components, project management and native platform conventions.

---

# 28. Target system architecture

Maintain a modular architecture with clear responsibility boundaries.

The shared spatial evidence model must feed independent but interoperable engines:

- Capture engine: ARKit and RoomPlan.
- Geometry engine: existing Swift geometry and Clipper2.
- CAD engine: Open CASCADE where justified.
- BIM engine: existing IFC functionality and IfcOpenShell.
- Reconstruction engine: photographic projection and Open3D.
- AI engine: controlled recognition and modeling.
- Visualization engine: native rendering and Three.js.
- Export engine: professional engineering and visualization deliverables.

Suggested new modules, subject to the initial architecture audit:

```text
RoomScanner/
    CAD/
        Core/
        Drawing2D/
        SolidModeling/
        Constraints/
        Snapping/
        Dimensions/
        Layers/
        Parametric/
        CADStudioView.swift

    BIM/
        Import/
        Validation/
        Properties/
        Comparison/

    Reconstruction/
        Capture/
        PhotoCoverage/
        DepthFusion/
        TextureProjection/
        Registration/
        Validation/

    AI/
        Recognition/
        GeometryProposals/
        Reconstruction/

ThirdParty/
    Clipper2/
    OpenCASCADE/

services/
    reconstruction/
    ifc-engine/
    cad-conversion/

web/
    dwalkscan-viewer/
```

Adapt this structure to the existing repository rather than duplicating established modules.

Use feature flags for experimental or incomplete integrations.

---

# 29. Performance and stability requirements

The application must remain responsive during complex operations.

Implement:

- Background processing
- Swift concurrency
- Bounded worker queues
- Cancellation
- Progress reporting
- Incremental geometry updates
- Mesh level of detail
- Spatial indexing
- Geometry caching
- Texture caching
- Lazy resource loading
- Memory budgeting
- Thermal throttling
- Efficient GPU rendering
- Crash-safe checkpoints
- Safe package writes
- Recovery from interrupted operations

Never perform expensive reconstruction, CAD Boolean operations or large file conversions on the main UI thread.

Do not degrade the existing RoomPlan capture reliability to achieve improved visual quality.

Benchmark memory usage, capture stability, processing duration, rendering performance and storage consumption using representative projects.

---

# 30. Security, privacy and licensing

Preserve local-first architecture.

Require explicit user authorization before uploading:

- Building scans
- Survey photographs
- Technical equipment photographs
- Floor plans
- BIM models
- Project metadata

Do not upload voice recordings to AI services.

Protect imported archives against path traversal, malformed geometry, oversized files and unsafe resource references.

Never expose API keys or personal project data in logs, source control or public web exports.

Perform a dependency licensing audit.

Pay particular attention to:

- MIT attribution requirements
- Open CASCADE LGPL obligations and exceptions
- IfcOpenShell LGPL obligations
- App Store distribution compatibility
- GPL dependencies
- Commercial DWG SDK requirements
- Third-party textures and model assets

Maintain third-party notices and required license files.

Do not introduce a dependency with unresolved licensing or incompatible distribution obligations.

---

# 31. Mandatory testing and acceptance criteria

Every phase must include automated tests and regression checks.

Test:

- Existing project package compatibility
- Geometry transformations
- Camera projection
- Image orientation
- Camera intrinsic scaling
- Depth reconstruction
- Polygon clipping
- Wall intersections
- CAD snapping
- Boolean operations
- Parametric regeneration
- Undo and redo
- IFC import and export
- DXF import and export
- Measurement consistency
- Texture projection
- Registration accuracy
- Memory limits
- Cancellation
- Storage migration
- Privacy controls
- Recovery after interruption

Use synthetic geometric fixtures with known dimensions.

Use physical reference measurements for real-world accuracy evaluation.

For each new geometry engine, compare results against established algorithms and independent reference tools.

Validate iOS and macOS builds.

Run existing CI and regression tests after every implementation phase.

Distinguish between:

- Unit-test verified
- Simulator verified
- macOS verified
- Physical LiDAR device verified
- External CAD interoperability verified
- Engineering accuracy independently verified

Never claim successful device testing when no device testing was performed.

Never claim a feature is complete merely because UI controls exist.

---

# 32. Implementation sequence and priorities

Implement in the following dependency-aware sequence.

### P0 — Foundation and immediate improvements

- Repository audit
- Spatial evidence architecture
- Camera calibration metadata
- Automatic photo capture
- Photographic coverage
- Native 2D CAD foundations
- Clipper2 integration
- Editable scanned floor plans
- Regression protection

### P1 — Professional engineering and visual quality

- Open CASCADE macOS prototype
- Parametric architectural solids
- Advanced Technik modeling
- Photo texture projection
- Vertex color baking
- Matched-camera comparison
- DXF import
- IFC import and validation

### P2 — Advanced reconstruction and interoperability

- Open3D depth fusion
- Multi-session reconstruction
- MEP connectivity and routing
- Advanced BIM editing
- STEP and IGES support
- Web digital twins
- Browser-based walkthrough

### P3 — Intelligent automation

- AI object reconstruction
- AI-assisted Scan-to-CAD
- AI-assisted Scan-to-BIM
- Intelligent equipment modeling
- Automatic geometry refinement proposals
- Advanced renovation workflows

Do not attempt all phases as one uncontrolled rewrite.

Each phase must leave the application in a stable, buildable and testable condition.

---

# 33. Development operating rules

For every implementation task:

1. Inspect existing functionality.
2. Identify reusable code.
3. Document the architectural decision.
4. Implement a focused improvement.
5. Add automated tests.
6. Run existing regression tests.
7. Verify supported platforms.
8. Review performance and privacy implications.
9. Update the implementation roadmap.
10. Create a focused commit or pull request.

Do not introduce:

- Placeholder functionality
- Fake measurement results
- Hardcoded demonstration geometry in production
- Unverified AI-generated measurements
- Silent error handling
- Duplicate engines without justification
- Broken import/export compatibility
- Unnecessary rewrites
- Unsupported accuracy claims

If a dependency, hardware requirement or licensing issue blocks implementation, document it and proceed with other independent improvements.

Use meaningful feature flags and clearly identify experimental functionality.

---

# 34. Required final product outcome

The completed dWalkScan platform should enable a user to:

1. Scan an entire building using an iPhone or iPad.
2. Automatically capture useful photographs and spatial evidence.
3. Review scanning quality and missing information.
4. Generate dimensioned architectural floor plans.
5. Correct and edit drawings using professional CAD tools.
6. Create parametric 3D building models.
7. Model technical equipment, pipes and ducts.
8. Produce realistic textured digital twins.
9. Compare reconstructed models with original photographs.
10. Import existing CAD and BIM models.
11. Compare actual building conditions against existing designs.
12. Plan renovations and technical installations.
13. Calculate validated material quantities.
14. Generate sections, elevations and engineering drawings.
15. Export interoperable CAD and BIM deliverables.
16. Share interactive 3D projects with clients.
17. Use AI to assist reconstruction and modeling without compromising measurement integrity.

The fundamental principle is:

**One spatial evidence foundation. Multiple professional engineering, design and visualization workflows.**

Measured geometry, inferred geometry and proposed design geometry must remain distinguishable throughout the entire application.

# FINAL EXECUTION DIRECTIVE

Begin by inspecting the current bau-scan repository and all relevant reference implementations.

Establish the baseline build and test status.

Create the master implementation roadmap and dependency audit.

Then immediately start implementing P0 improvements using the existing architecture.

Continue through subsequent phases in controlled, independently verifiable increments.

Do not stop at architecture proposals, mockups or documentation. Produce functional implementations, automated tests and validated integrations.

Preserve everything that already works in dWalkScan while progressively transforming it into a professional, reliable and extensible Scan-to-CAD-to-BIM and AI Digital Twin platform.
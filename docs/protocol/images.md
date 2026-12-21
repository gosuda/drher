# drher protocol: Images

## Reserved image feature

Feature bit 0 names a possible later `Images` feature. It is not a reserved wire bit.
`Placement` names a position by stable `AssetKey`. `Asset` names a separate bounded transfer for that key.
An offer can set this bit. A version 1 selection MUST clear it. In version 1 both ends MUST NOT send image records.
Without the feature or the asset, the Client MUST display the cells.

def merge_intervals(intervals):
    if not intervals:
        return []
    
    # Sort by start time: O(N log N)
    intervals.sort(key=lambda x: x[0])
    
    merged = [intervals[0]]
    for current in intervals[1:]:
        prev_start, prev_end = merged[-1]
        curr_start, curr_end = current
        
        # Overlap exists if current start is before or at previous end
        if curr_start <= prev_end:
            # Update the last interval's end to the max of both
            merged[-1] = (prev_start, max(prev_end, curr_end))
        else:
            merged.append(current)
            
    return merged

# Example: [[1,3],[2,6],[8,10]] -> [[1,6],[8,10]]
lst = [[1,3],[2,6],[8,10]]
lst1 = merge_intervals(lst)
print(lst1)
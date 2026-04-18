import sys

print(sys.version)

name = 'Bill'
age = 58

print(type(name))
print(type(age))

if type(name) is str:
    print(f"name is string type. name = {name}")

if isinstance(age, int):
    print(f"age is number type. age = {age}")

'''
type: 
list = [1,3,6,8,9], x = list((1,3,6,7))
tuple = (1,3,5), x= tuple((1,3,5))
set = {1,3,5}, x = set((1,3,5))
dict = {"name": "Bill", "age": 58}, x = dict(name="Bill", age=58)
'''

lst = list((1,6,7,8))
print(lst)
tpl = tuple((1,6,7,8))
print(tpl)
st = set((1,6,7,8))
print(st)
dic = dict(name="Bill", age=58)
print(dic)

import random
num = random.randrange(1,10)
print(num)

# https://www.w3schools.com/python/python_casting.asp

a = 38.88
b = int(a)
print(b)
c = round(a)
print(c)

import math
d = math.ceil(a)
print(d)
